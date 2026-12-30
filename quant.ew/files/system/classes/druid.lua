-- Turning into animals. Whoever holds the staff of an animal is that animal. This isn't the game's polymorph: they stay
-- the same player and keep their inventory, perks and health, only what others see and how they move is different.
--
-- An animal has its own health and resistances. Damage only gets to the player when the animal has no health left, then
-- they are human again until the staff has recovered. That also happens while another staff is used, so it's good to
-- have several of them. The player's own game counts all of that, others only have to know who is human.
--
-- Every game draws the animals of all players. What they do is in form_attacks.lua.

local form_attacks = dofile_once("mods/quant.ew/files/system/classes/form_attacks.lua")
local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local melee = dofile_once("mods/quant.ew/files/system/classes/melee.lua")
local on_hit = dofile_once("mods/quant.ew/files/system/classes/on_hit.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local speed = dofile_once(dir .. "speed.lua")
local stamina = dofile_once(dir .. "stamina.lua")
local tools = dofile_once(dir .. "attack_tools.lua")

local rpc = net.new_rpc_namespace()

local druid = {}

local TAG = "ew_form"
local HEALTH_VAR = "ew_form_health"
local ABSORB_SCRIPT = dir .. "forms/absorb.lua"
local DEFAULT_KEY = 20 -- Q
local FEET_Y = tools.FEET_Y
-- Animals turn around this point, it's that much above their feet.
local MIDDLE = 6
-- Damage in the game's files is this much smaller than what players see.
local HP = 25
-- The level of a staff can change, that's checked after this many frames.
local CHECK_INTERVAL = 20
local RECOVERY_INTERVAL = 30
-- Pressing the button a bit too early still counts.
local BUFFER_FRAMES = 15
-- The animal blinks for this long when it's hurt.
local HURT_FRAMES = 12
-- In pixels per frame.
local RUN_SPEED = 1.1
local WALK_SPEED = 0.15
-- Shorter ones are only bumps in the ground.
local AIR_FRAMES = 5
-- Which types of damage a resistance is for, as bits of what the game says about it.
local DAMAGE_TYPES = {
    { "projectile", 2 },
    { "explosion", 4 },
    { "melee", 1 + 8 + 2048 },
    { "fire", 16 },
    { "ice", 4096 },
    { "electricity", 128 },
    { "impact", 64 + 512 + 1024 + 16384 },
    { "toxic", 32768 + 65536 },
}
-- The mod kills players with it when the run ends.
local CURSE = 524288

local gui = GuiCreate()

-- peer id -> `wand`, `staff`, what it has at the moment (`weapon`, `element`, `bonus`), the `picture` and how they
-- move. `is_animal` is false while the staff has to recover.
local forms = {}
-- peer id -> true while they can't be an animal
local humans = {}
-- staff -> `health` from 0 to 1, `is_empty` and `last_damage`. Only the ones of the local player.
local pools = {}
-- staff -> frame when its ability can be used again
local ready = {}
-- player -> true, if the game was closed while they were an animal their body is still invisible
local checked_bodies = {}
local were_leftovers_removed = false
-- Animals that were explained already.
local hints = {}
local wants_ability_until = 0
local last_flying
-- For the health that druids get when they change.
local last_animal
local next_heal = 0

---- Health of the animals

local function is_druid()
    return ctx.my_player.class == "druid"
end

local function get_health_var(staff)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(staff, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == HEALTH_VAR then
            return var
        end
    end
end

local function get_pool(staff)
    local pool = pools[staff]
    if pool == nil then
        pool = { health = 1, is_empty = false, last_damage = -info.FORM_WAIT }
        local var = get_health_var(staff)
        if var ~= nil then
            pool.health = math.max(0, math.min(1, ComponentGetValue2(var, "value_float")))
            pool.is_empty = ComponentGetValue2(var, "value_bool")
        end
        pools[staff] = pool
    end
    return pool
end

-- It's in the staff, so it's still the same when somebody else takes it, or after the game was closed.
local function save_pool(staff, pool)
    local var = get_health_var(staff)
        or EntityAddComponent2(staff, "VariableStorageComponent", { name = HEALTH_VAR, value_float = 1 })
    ComponentSetValue2(var, "value_float", pool.health)
    ComponentSetValue2(var, "value_bool", pool.is_empty)
end

-- Same units as the health of players.
function druid.get_max_health(weapon, level)
    local growth = item_level.get_multiplier(level, info.FORM_HEALTH_GROWTH)
    return weapon.health / HP * growth * (is_druid() and 1 + info.DRUID_HEALTH / 100 or 1)
end

local function get_mine()
    local form = forms[ctx.my_id]
    if form ~= nil and form.is_animal then
        return form
    end
end

function form_attacks.restore(player, percent)
    local form = get_mine()
    if player == ctx.my_player.entity and form ~= nil then
        local pool = get_pool(form.wand)
        pool.health = math.min(1, pool.health + percent / 100)
    end
end

function form_attacks.reset_ability(player, frames)
    local form = get_mine()
    if player == ctx.my_player.entity and form ~= nil then
        ready[form.wand] = GameGetFrameNum() + frames
    end
end

local function get_resistance(weapon, types)
    for _, kind in ipairs(DAMAGE_TYPES) do
        if bit.band(types, kind[2]) ~= 0 then
            return weapon.resistance[kind[1]] or 0
        end
    end
    return weapon.resistance.other or 0
end

-- Called by forms/absorb.lua before the local player is hurt. Returns how much damage is left for them.
function druid.absorb(damage, types)
    local form = get_mine()
    types = types or 0
    if form == nil or bit.band(types, CURSE) ~= 0 then
        return damage
    end
    local player, pool = ctx.my_player.entity, get_pool(form.wand)
    if pool.is_empty then
        return damage
    end
    local ride = melee.get_ride(player)
    for _, percent in ipairs({
        get_resistance(form.weapon, types),
        form_attacks.get_guard(player),
        ride ~= nil and ride.guard or 0,
    }) do
        damage = damage * (1 - percent / 100)
    end
    local max = druid.get_max_health(form.weapon, item_level.get(form.wand))
    local left = pool.health * max - damage
    form_attacks.on_damage(player)
    pool.last_damage = GameGetFrameNum()
    pool.is_hurt = true
    pool.health = math.max(0, left / max)
    if left > 0 then
        return 0
    end
    -- The rest of this happens in the next frame, this is called in the middle of something else.
    pool.is_empty = true
    return -left
end

util.add_cross_call("ew_druid_absorb", druid.absorb)

local function add_absorb_script(player)
    for _, script in ipairs(EntityGetComponentIncludingDisabled(player, "LuaComponent") or {}) do
        if ComponentGetValue2(script, "script_damage_about_to_be_received") == ABSORB_SCRIPT then
            return
        end
    end
    EntityAddComponent2(player, "LuaComponent", { script_damage_about_to_be_received = ABSORB_SCRIPT })
end

local function recover(player)
    if GameGetFrameNum() % RECOVERY_INTERVAL ~= 11 then
        return
    end
    local mine = get_mine()
    for _, staff in ipairs(wands.get_all(player)) do
        local core = fitting.get_core(staff)
        if core ~= nil and info.get_form(core.id) ~= nil then
            local pool = get_pool(staff)
            local rate = info.FORM_RECOVERY
            if mine ~= nil and mine.wand == staff then
                local is_calm = GameGetFrameNum() - pool.last_damage > info.FORM_WAIT
                rate = is_calm and info.FORM_RECOVERY_IN_USE or 0
            end
            rate = rate * (is_druid() and info.DRUID_RECOVERY or 1)
            pool.health = math.min(1, pool.health + rate * RECOVERY_INTERVAL / 60)
            if pool.is_empty and pool.health >= info.FORM_RECOVERED then
                pool.is_empty = false
            end
            save_pool(staff, pool)
        end
    end
    for staff, _ in pairs(pools) do
        if not EntityGetIsAlive(staff) then
            pools[staff], ready[staff] = nil, nil
        end
    end
end

---- Who is an animal

rpc.opts_reliable()
function rpc.set_human(is_human)
    humans[ctx.rpc_peer_id] = is_human or nil
end

local function set_human(is_human)
    if (humans[ctx.my_id] == true) ~= is_human then
        humans[ctx.my_id] = is_human or nil
        rpc.set_human(is_human)
    end
end

-- For players that have just joined.
function druid.send_state()
    rpc.set_human(humans[ctx.my_id] == true)
end

---- The body of the player

local function set_visible(sprite, is_visible)
    if ComponentGetValue2(sprite, "visible") ~= is_visible then
        ComponentSetValue2(sprite, "visible", is_visible)
    end
end

-- The mark where they aim is another sprite, that one stays.
local function set_body_visible(player, is_visible)
    for _, sprite in ipairs(EntityGetComponentIncludingDisabled(player, "SpriteComponent", "character") or {}) do
        set_visible(sprite, is_visible)
    end
    for _, child in ipairs(EntityGetAllChildren(player) or {}) do
        local name = EntityGetName(child)
        if name == "arm_r" then
            for _, sprite in ipairs(EntityGetComponentIncludingDisabled(child, "SpriteComponent") or {}) do
                set_visible(sprite, is_visible)
            end
        elseif name == "cape" then
            local cape = EntityGetFirstComponentIncludingDisabled(child, "VerletPhysicsComponent")
            if cape ~= nil and ComponentGetIsEnabled(cape) ~= is_visible then
                EntitySetComponentIsEnabled(child, cape, is_visible)
            end
        end
    end
end

local function set_image(form, tag, file, offset_x, offset_y)
    local sprite = EntityGetFirstComponentIncludingDisabled(form.picture, "SpriteComponent", tag)
    ComponentSetValue2(sprite, "image_file", dir .. "forms/" .. file)
    if offset_x ~= nil then
        ComponentSetValue2(sprite, "offset_x", offset_x)
        ComponentSetValue2(sprite, "offset_y", offset_y)
    end
    EntityRefreshSprite(form.picture, sprite)
end

local function draw(form, x, y, animation, rotation, turn, alpha)
    if form.picture == nil or not EntityGetIsAlive(form.picture) then
        form.picture = EntityLoad(dir .. "forms/form.xml", x, y + FEET_Y)
        form.animation, form.image, form.alpha = nil, nil, nil
    end
    local image = form.staff.file .. "_" .. (form.element and form.element.file or "")
    if form.image ~= image then
        form.image = image
        local gem = form.staff.gem
        set_image(form, "animal", form.staff.file .. ".xml")
        local gem_image = "gem" .. (form.element and "_" .. form.element.file or "") .. ".png"
        set_image(form, "gem", gem_image, 1.5 - gem[1], 1.5 - gem[2])
    end
    if form.animation ~= animation then
        form.animation = animation
        tools.set_animation(form.picture, animation)
    end
    if form.alpha ~= alpha then
        form.alpha = alpha
        tools.set_alpha(form.picture, alpha)
    end
    x = x - math.sin(rotation) * MIDDLE
    y = y + FEET_Y - MIDDLE + math.cos(rotation) * MIDDLE
    EntitySetTransform(form.picture, x, y, rotation, turn, 1)
end

local function show_change(x, y)
    EntityLoad(dir .. "forms/change.xml", x, y - 3)
    GamePlaySound("data/audio/Desktop/misc.bank", "misc/root_grow", x, y)
end

-- The player is human again.
local function end_form(form, player)
    if form.picture ~= nil and EntityGetIsAlive(form.picture) then
        EntityKill(form.picture)
    end
    form.picture = nil
    if player ~= nil and EntityGetIsAlive(player) then
        set_body_visible(player, true)
    end
end

local function remove(peer_id)
    local form = forms[peer_id]
    if form ~= nil and form.is_animal then
        end_form(form, form.player)
    end
    forms[peer_id] = nil
end

---- Every frame

-- Returns nil if this player doesn't hold the staff of an animal.
local function get_form(peer_id, player_data)
    local wand = tools.get_held(player_data)
    if wand == nil then
        remove(peer_id)
        return
    end
    local form = forms[peer_id]
    local frame = GameGetFrameNum()
    if form ~= nil and form.wand == wand and form.player == player_data.entity and frame < form.next_check then
        return form.staff ~= nil and form or nil
    end
    local staff, element = melee.inspect(wand)
    if staff == nil or not staff.is_form then
        remove(peer_id)
        -- Other things don't have to be checked on every frame either.
        forms[peer_id] = { wand = wand, player = player_data.entity, next_check = frame + CHECK_INTERVAL }
        return
    end
    if form == nil or form.wand ~= wand or form.player ~= player_data.entity then
        remove(peer_id)
        local x, y, _, scale_x = EntityGetTransform(player_data.entity)
        form = { x = x, y = y, turn = scale_x >= 0 and 1 or -1, vx = 0, air_frames = 0, is_animal = false }
        forms[peer_id] = form
    end
    form.wand, form.player, form.staff, form.element = wand, player_data.entity, staff, element
    form.weapon = melee.get_improved(staff, wand)
    form.bonus = on_hit.get_bonus(on_hit.get_spells(wand), player_data.entity)
    form.next_check = frame + CHECK_INTERVAL
    return form
end

local function get_alpha(form)
    if form.hurt_frame ~= nil and GameGetFrameNum() - form.hurt_frame < HURT_FRAMES then
        return math.floor((GameGetFrameNum() - form.hurt_frame) / 3) % 2 == 0 and 0.4 or 1
    end
    return form_attacks.is_hidden(form.player) and 0.35 or 1
end

local function update_form(form)
    local player = form.player
    local x, y, _, scale_x = EntityGetTransform(player)
    local dx, dy = x - form.x, y - form.y
    form.x, form.y = x, y
    if math.abs(dx) > 40 or math.abs(dy) > 40 then
        -- Teleported.
        dx, dy = 0, 0
    end
    -- Positions of the others don't change on every frame.
    form.vx = form.vx * 0.7 + dx * 0.3
    local distance = math.abs(form.vx)
    local is_on_ground = RaytracePlatforms(x, y, x, y + FEET_Y + 5)
    form.air_frames = is_on_ground and 0 or form.air_frames + 1
    form.is_attacking = melee.is_attacking(player)
    if distance > WALK_SPEED then
        form.turn = form.vx > 0 and 1 or -1
    else
        form.turn = scale_x >= 0 and 1 or -1
    end

    local animation, rotation, turn = form_attacks.move(player, form.wand, form, dx, dy, is_on_ground)
    local alpha = get_alpha(form)
    local ride = melee.get_ride(player)
    set_body_visible(player, false)
    if ride ~= nil then
        local is_climbing = rotation ~= nil and math.abs(rotation) > 0.5
        turn = is_climbing and turn or ride.turn
        form.turn = ride.turn
        rotation = (rotation or 0) - ride.tilt * ride.turn + (ride.spin or 0) * ride.turn
        draw(form, x, y, ride.animation, rotation, turn, ride.is_hidden and 0 or math.min(alpha, ride.alpha))
        return
    end
    if animation == nil then
        animation = "stand"
        if form.air_frames > AIR_FRAMES then
            animation = "jump"
        elseif distance > RUN_SPEED then
            animation = "run"
        elseif distance > WALK_SPEED then
            animation = "walk"
        end
    end
    draw(form, x, y, animation, rotation or 0, turn or form.turn, alpha)
end

-- Returns whether they are an animal now.
local function update_state(form, is_human)
    local is_animal = not is_human
    if is_animal ~= form.is_animal then
        form.is_animal = is_animal
        show_change(form.x, form.y)
        if not is_animal then
            end_form(form, form.player)
        end
    end
    return is_animal
end

---- The local player

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_dash") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_key_name()
    return get_key() == DEFAULT_KEY and "Q" or "Dash button"
end

-- What animals need to fly is taken from how long the player can fly, that isn't changed itself. Some never have to
-- stop, and some can't fly at all.
local function update_flying(form, player)
    local character_data = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if character_data == nil then
        return
    end
    local left = ComponentGetValue2(character_data, "mFlyingTimeLeft")
    local weapon = form.weapon
    if weapon.flies then
        left = tonumber(ComponentGetMetaCustom(character_data, "fly_time_max")) or 3
    elseif weapon.energy == 0 then
        left = 0
    else
        -- It's in seconds, larger changes come from something else.
        local used = (last_flying or left) - left
        if used > 0 and used < 0.1 then
            left = math.max(0, left - used * (1 / weapon.energy - 1))
        end
    end
    last_flying = left
    ComponentSetValue2(character_data, "mFlyingTimeLeft", left)
end

local function update_breathing(form, player)
    local damage_model = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if form.weapon.breathes and damage_model ~= nil then
        ComponentSetValue2(damage_model, "air_in_lungs", ComponentGetValue2(damage_model, "air_in_lungs_max"))
    end
end

local function get_cooldown(weapon)
    return math.floor(weapon.cooldown * (is_druid() and info.DRUID_COOLDOWN or 1) + 0.5)
end

local function start_ability(player, wand, weapon, angle, cursor_x, cursor_y)
    local ability = form_attacks.abilities[weapon.ability]
    return melee.start_ability(player, wand, ability, angle, { cursor_x = cursor_x, cursor_y = cursor_y })
end

rpc.opts_reliable()
function rpc.start_ability(angle, cursor_x, cursor_y)
    local player = ctx.rpc_player_data and ctx.rpc_player_data.entity
    local wand = player ~= nil and tools.get_held(ctx.rpc_player_data)
    if not wand then
        return
    end
    local weapon = melee.inspect(wand)
    if weapon ~= nil and weapon.is_form then
        start_ability(player, wand, weapon, angle, cursor_x, cursor_y)
    end
end

local function update_ability(form, player)
    local frame = GameGetFrameNum()
    local is_pressed = InputIsKeyJustDown(get_key()) and not ctx.is_texting and not ctx.is_inventory_open
    if is_pressed and form.ability ~= nil and not form.ability.is_done then
        -- Some of them end when it's pressed again.
        form.ability.wants_end = true
        return
    end
    if is_pressed then
        wants_ability_until = frame + BUFFER_FRAMES
    end
    if frame > wants_ability_until or frame < (ready[form.wand] or 0) or melee.is_attacking(player) then
        return
    end
    wants_ability_until = 0
    local problem = form_attacks.get_problem(form.weapon, player)
    if problem ~= nil then
        GamePrint(problem)
        return
    end
    local angle = tools.get_aim(player)
    local cursor_x, cursor_y = tools.get_cursor(player)
    ready[form.wand] = frame + get_cooldown(form.weapon)
    rpc.start_ability(angle, cursor_x, cursor_y)
    form.ability = start_ability(player, form.wand, form.weapon, angle, cursor_x, cursor_y)
end

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw_status(form, pool)
    stamina.show_bar(pool.health, form.is_animal and "form" or "form_empty")
    if ctx.is_inventory_open then
        return
    end
    local text
    local wait = (ready[form.wand] or 0) - GameGetFrameNum()
    if not form.is_animal then
        text = "Recovers"
    elseif wait > 0 then
        text = string.format("%s %.1f", form.weapon.ability_name, wait / 60)
    else
        return
    end
    local gui_x, gui_y = world2gui(form.x, form.y + 14)
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiZSetForNextWidget(gui, 11)
    GuiColorSetForNextWidget(gui, 0.75, 1, 0.75, 0.9)
    GuiText(gui, gui_x - GuiGetTextDimensions(gui, text) / 2, gui_y, text)
end

local function show_hint(form)
    local staff = form.staff
    if hints[staff.id] == nil then
        hints[staff.id] = true
        GamePrint("You are a " .. staff.animal .. ". " .. staff.hint)
        GamePrint((string.gsub(staff.ability_text, "^Q", get_key_name())))
    end
end

-- Druids get a bit of health when they turn into another animal than the last one.
local function heal_by_change(form, player)
    local frame = GameGetFrameNum()
    if last_animal == form.staff.id then
        return
    end
    local is_first = last_animal == nil
    last_animal = form.staff.id
    if is_first or not is_druid() or frame < next_heal or not stats.heal(player, info.DRUID_CHANGE_HEAL) then
        return
    end
    next_heal = frame + info.DRUID_CHANGE_FRAMES
    EntityLoad(dir .. "heal_spark.xml", form.x, form.y - 4)
end

local function update_mine(form)
    local player, pool = form.player, get_pool(form.wand)
    if pool.is_hurt then
        -- Their own health doesn't change, so the game doesn't show anything.
        pool.is_hurt = nil
        form.hurt_frame = GameGetFrameNum()
        EntityLoad(dir .. "forms/bleed.xml", form.x, form.y - 2)
    end
    if update_state(form, pool.is_empty) then
        update_form(form)
        local weapon = form.weapon
        speed.want(weapon.speed * form_attacks.get_speed(player), weapon.jump, weapon.fly)
        update_flying(form, player)
        update_breathing(form, player)
        show_hint(form)
        heal_by_change(form, player)
        update_ability(form, player)
    else
        -- The staff can't attack without the animal.
        fitting.block_shots(form.wand, 3)
        last_flying = nil
        if form.was_animal then
            -- A short moment to get away.
            LoadGameEffectEntityTo(player, dir .. "dash_protection.xml")
        end
        if not form.was_told then
            form.was_told = true
            GamePrint("The " .. form.staff.animal .. " has to recover, use another staff until then")
        end
    end
    form.was_animal = form.is_animal
    set_human(pool.is_empty)
    draw_status(form, pool)
end

---- Used by other files

function druid.is_animal(peer_id)
    return forms[peer_id] ~= nil and forms[peer_id].is_animal == true
end

function druid.update()
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    if not were_leftovers_removed then
        -- They are saved with the world if the game is closed.
        were_leftovers_removed = true
        for _, entity in ipairs(EntityGetWithTag(TAG) or {}) do
            EntityKill(entity)
        end
    end
    local has_mine = false
    for peer_id, player_data in pairs(ctx.players) do
        local entity = player_data.entity
        if entity ~= nil and EntityGetIsAlive(entity) and not checked_bodies[entity] then
            checked_bodies[entity] = true
            set_body_visible(entity, true)
        end
        local form = get_form(peer_id, player_data)
        if form ~= nil and peer_id == ctx.my_id then
            has_mine = true
            update_mine(form)
        elseif form ~= nil and update_state(form, humans[peer_id] == true) then
            update_form(form)
        end
        if form ~= nil and form.is_animal then
            melee.hide_wand(form.wand)
        end
    end
    for peer_id, _ in pairs(forms) do
        if ctx.players[peer_id] == nil then
            remove(peer_id)
        end
    end
    if not has_mine then
        last_flying = nil
        set_human(false)
    end
    local player = player_fns.is_my_player_in_control() and ctx.my_player.entity or nil
    if player ~= nil then
        add_absorb_script(player)
        recover(player)
    end
end

return druid
