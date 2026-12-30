-- How weapons of warriors and horses attack. The types are like the ones of Terraria and Starbound:
--   combo: two wide swings, then a lunge
--   stab: quick stabs, much stronger from behind
--   thrust: far, through everyone in a line, stronger at the tip
--   whirl: a full circle
--   smash: wind up while the button is held, a wave goes through the ground after the hit
--   flail: spins while the button is held, and is thrown when it's released
--   boomerang: hits on the way out and on the way back, and can't be thrown again before that
--   yoyo: follows the cursor while the button is held
--   charge: a horse runs over everyone in its way, nothing hurts the rider during it. See riding.lua for everything
--     else about horses.
--
-- The spell of a weapon only creates an invisible projectile, everyone's game sees that and does the whole attack by
-- itself, like with all other shots. Hits aren't left to the game: a blade isn't a point that flies, one swing should
-- hit everyone only once, and warriors get something for each hit.

local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local gun_parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local on_hit = dofile_once(dir .. "on_hit.lua")
local stamina = dofile_once(dir .. "stamina.lua")

local melee = {}

-- Who attacks is this much above the position of the player.
local HAND_Y = -4
-- In radians. Blades don't jump further than this between two checks.
local STEP = 0.1
local CRIT_MULTIPLIER = 5
-- The combo starts over after this many frames.
local COMBO_FRAMES = 50
-- Attacks that hit the same enemy again only do so after this many frames.
local HIT_AGAIN = 12
-- Something is wrong if an attack takes longer than this and the button isn't held.
local MAX_FRAMES = 600
local MAX_DISTANCE = 500
-- One attack can't make more holes than this in the ground, and there is some space between them.
local MAX_HOLES = 10
-- For the element that hurts everyone around whoever was hit.
local WAVE_RADIUS = 40
local WAVE_FORCE = 130
-- Horses. Steeper charges are only possible for the ones that can fly, in radians.
local MAX_ANGLE_UP = math.rad(40)
local MAX_ANGLE_DOWN = math.rad(25)
-- Where the body is: its middle is this much above the position of the rider. It ends this far in front of them and
-- behind them, together with `width`.
local HORSE_Y = -3
local HORSE_FRONT, HORSE_BACK = 11, 4
-- A horse that keeps running through somebody hurts them again after this many frames.
local TRAMPLE_AGAIN = 24
-- Charges protect the rider for a bit longer than they take.
local PROTECTION_FRAMES = 5
-- Part of the speed that is left after a charge.
local SPEED_LEFT = 0.35
local FLAME_DISTANCE = 9
local FLAME_FRAMES = 110
local FLAME_AGAIN = 30
local TWO_PI = 2 * math.pi

local by_file = {}
for _, list in ipairs({ info.WEAPONS, info.HORSES }) do
    for _, weapon in ipairs(list) do
        by_file[info.get_blade_file(weapon)] = weapon
    end
end

-- All of them that are going on, of all players.
local attacks = {}
-- player -> what they did before: `step` of the combo and `last` frame.
local fighters = {}
-- weapon -> frame when it's shown again. The moving picture of the attack replaces the one in the hand.
local hidden = {}
-- player -> what their horse does when it runs over somebody without charging
local tramplers = {}
-- What charges have left on the ground: `attack`, `x`, `y` and `finish` in frames.
local flames = {}

-- Set by warrior.lua.
melee.get_multiplier = function(shooter, weapon)
    return 1
end
melee.on_hit = function(shooter) end

function melee.get_weapon(projectile)
    return by_file[EntityGetFilename(projectile)]
end

-- Some elements of guns are different here.
function melee.get_element(action_id)
    local element = gun_parts.get_element(action_id)
    if element ~= nil and element.instead ~= nil then
        return gun_parts.get_element(element.instead)
    end
    return element
end

-- Returns the weapon that belongs to a wand, and its element if it has one.
function melee.inspect(wand)
    local core = fitting.get_core(wand)
    local weapon = core and info.get_weapon(core.id)
    if weapon == nil then
        return
    end
    local element
    for _, card in ipairs(fitting.get_cards(wand)) do
        element = element or melee.get_element(card.id)
    end
    return weapon, element
end

-- Returns the same weapon, but with everything that its parts and its level change.
function melee.get_improved(weapon, wand)
    local total = { damage = 0, reach = 0, delay = 0, knockback = 0, crit = 0, stamina = 0, dig = 0 }
    for _, effect in ipairs({ "trample", "speed", "jump" }) do
        total[effect] = 0
    end
    local _, kit = fitting.get_core(wand)
    for _, card in ipairs(fitting.get_cards(wand)) do
        local part = kit.get_attachment(card.id)
        for effect, sum in pairs(total) do
            total[effect] = sum + (part and part.effects[effect] or 0)
        end
    end
    local function change(value, effect)
        return value and value * (1 + total[effect] / 100)
    end
    local level = item_level.get_multiplier(item_level.get(wand))
    local improved = setmetatable({
        damage = change(weapon.damage, "damage") * level,
        level = level,
        knockback = change(weapon.knockback, "knockback"),
        reach = change(weapon.reach, "reach"),
        throw = change(weapon.throw, "reach"),
        stamina = change(weapon.stamina, "stamina"),
        throw_stamina = change(weapon.throw_stamina, "stamina"),
        trample = change(weapon.trample, "trample"),
        speed = change(weapon.speed, "speed"),
        jump = change(weapon.jump, "jump"),
        crit = (weapon.crit or 0) + total.crit,
        dig = weapon.dig + total.dig,
        -- Less is faster, for attacks that take as long as the player wants.
        pace = gun_parts.get_delay_multiplier(total.delay),
        base = weapon,
    }, { __index = weapon })
    -- The tip of the picture has to be where the hits are.
    improved.scale = info.get_scale(improved)
    return improved
end

---- Players

local function get_controls(player)
    return EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
end

local function get_hand(player)
    local x, y = EntityGetTransform(player)
    return x, y + HAND_Y
end

local function get_aim(player)
    local x, y = 0, 0
    local controls = get_controls(player)
    if controls ~= nil then
        x, y = ComponentGetValue2(controls, "mAimingVectorNormalized")
    end
    if x == 0 and y == 0 then
        local _, _, _, scale_x = EntityGetTransform(player)
        x = scale_x
    end
    return math.atan2(y, x)
end

local function get_cursor(player)
    local controls = get_controls(player)
    local is_gamepad = player == ctx.my_player.entity and GameGetIsGamepadConnected()
    return ComponentGetValue2(controls, is_gamepad and "mGamePadCursorInWorld" or "mMousePosition")
end

local function is_holding(attack)
    local controls = get_controls(attack.shooter)
    return controls ~= nil
        and not stamina.is_exhausted(attack.shooter)
        and ComponentGetValue2(controls, "mButtonDownFire")
        and player_fns.get_active_held_item(attack.shooter) == attack.wand
end

-- Only the player's own game decides when their weapon can be used again.
local function block(attack, frames)
    if attack.shooter == ctx.my_player.entity and EntityGetIsAlive(attack.wand) then
        fitting.block_shots(attack.wand, frames)
    end
end

local function push_player(attack, angle, speed)
    if attack.shooter == ctx.my_player.entity then
        local character_data = EntityGetFirstComponentIncludingDisabled(attack.shooter, "CharacterDataComponent")
        if character_data ~= nil then
            local vx, vy = ComponentGetValue2(character_data, "mVelocity")
            ComponentSetValue2(character_data, "mVelocity", vx + math.cos(angle) * speed, vy + math.sin(angle) * speed)
        end
    end
end

---- Pictures

local function create_picture(image, offset_x, offset_y, z)
    local entity = EntityLoad(dir .. "picture.xml", 0, 0)
    local sprite = EntityGetFirstComponentIncludingDisabled(entity, "SpriteComponent")
    ComponentSetValue2(sprite, "image_file", image)
    ComponentSetValue2(sprite, "offset_x", offset_x)
    ComponentSetValue2(sprite, "offset_y", offset_y)
    ComponentSetValue2(sprite, "z_index", z or -1.6)
    EntityRefreshSprite(entity, sprite)
    return entity
end

local function get_picture(attack, name, ...)
    local picture = attack.pictures[name]
    if picture == nil or not EntityGetIsAlive(picture) then
        attack.pictures[name] = create_picture(...)
    end
    return attack.pictures[name]
end

local function set_wand_visible(wand, is_visible)
    if EntityGetIsAlive(wand) then
        local sprite = EntityGetFirstComponentIncludingDisabled(wand, "SpriteComponent", "item")
        if sprite ~= nil and ComponentGetValue2(sprite, "visible") ~= is_visible then
            ComponentSetValue2(sprite, "visible", is_visible)
        end
    end
end

function melee.hide_wand(wand)
    hidden[wand] = GameGetFrameNum() + 2
    set_wand_visible(wand, false)
end

local function hide_wand(attack)
    melee.hide_wand(attack.wand)
end

local function show_wands()
    for wand, frame in pairs(hidden) do
        if GameGetFrameNum() >= frame then
            hidden[wand] = nil
            set_wand_visible(wand, true)
        end
    end
end

-- `distance` is how far the hand is from this position. `turn` is 1 or -1, so that the edge is in front.
local function draw_weapon(attack, x, y, angle, distance, turn)
    hide_wand(attack)
    local weapon = attack.weapon
    local image = info.get_image("large/" .. weapon.file, attack.element)
    local grip_x, grip_y = weapon.grip[1] * info.LARGE, (weapon.grip[2] + 0.5) * info.LARGE
    local picture = get_picture(attack, "weapon", image, grip_x, grip_y)
    x, y = x + math.cos(angle) * distance, y + math.sin(angle) * distance
    EntitySetTransform(picture, x, y, angle, weapon.scale, weapon.scale * turn)
end

-- `swept` is how far the weapon was swung already, the trail can't be longer than that.
local function draw_trail(attack, x, y, angle, turn, swept)
    local span
    for _, candidate in ipairs(info.TRAIL_SPANS) do
        if math.deg(swept) >= candidate - 5 then
            span = candidate
        end
    end
    if span == nil then
        return
    end
    if attack.trail_span ~= span and attack.pictures.trail ~= nil then
        EntityKill(attack.pictures.trail)
        attack.pictures.trail = nil
    end
    attack.trail_span = span
    local image = info.get_image("trails/" .. attack.weapon.trail .. "_" .. span, attack.element)
    local picture = get_picture(attack, "trail", image, 0, info.TRAIL_SIZE, -1.5)
    local scale = attack.weapon.reach / info.TRAIL_SIZE
    EntitySetTransform(picture, x, y, angle, scale, scale * turn)
end

local function draw_line(attack, image, x1, y1, x2, y2)
    local picture = get_picture(attack, "line", dir .. "weapons/" .. image .. ".png", 0, 0.5, -1.4)
    local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    EntitySetTransform(picture, x1, y1, math.atan2(y2 - y1, x2 - x1), math.max(0.01, length), 1)
end

---- Hits

-- `width` is how much space there is around it, as weapons aren't thin lines.
local function get_box(entity, width)
    local x, y, _, scale_x = EntityGetTransform(entity)
    local box
    for _, hitbox in ipairs(EntityGetComponent(entity, "HitboxComponent") or {}) do
        local offset_x, offset_y = ComponentGetValue2(hitbox, "offset")
        local left = ComponentGetValue2(hitbox, "aabb_min_x") + offset_x
        local right = ComponentGetValue2(hitbox, "aabb_max_x") + offset_x
        if scale_x < 0 then
            left, right = -right, -left
        end
        local top = ComponentGetValue2(hitbox, "aabb_min_y") + offset_y
        local bottom = ComponentGetValue2(hitbox, "aabb_max_y") + offset_y
        box = box or { left = left, right = right, top = top, bottom = bottom }
        box.left, box.right = math.min(box.left, left), math.max(box.right, right)
        box.top, box.bottom = math.min(box.top, top), math.max(box.bottom, bottom)
    end
    box = box or { left = -4, right = 4, top = -8, bottom = 3 }
    return {
        left = x + box.left - width,
        right = x + box.right + width,
        top = y + box.top - width,
        bottom = y + box.bottom + width,
    }
end

-- Returns how far along the line it gets into the box, from 0 to 1, or nil if it doesn't.
local function get_entry(box, x1, y1, x2, y2)
    local first, last = 0, 1
    local function clip(start, change, low, high)
        if change == 0 then
            return start >= low and start <= high
        end
        local a, b = (low - start) / change, (high - start) / change
        first = math.max(first, math.min(a, b))
        last = math.min(last, math.max(a, b))
        return first <= last
    end
    if clip(x1, x2 - x1, box.left, box.right) and clip(y1, y2 - y1, box.top, box.bottom) then
        return first
    end
end

local function is_friend(shooter, entity)
    return entity == shooter
        or EntityHasTag(entity, "ew_summon")
        or EntityGetHerdRelationSafe(shooter, entity) >= 90
end

-- Everyone who could be hit at the moment, or also those who were hit just now.
local function find_targets(attack, x, y, radius, is_for_all)
    local targets = {}
    local width = attack.weapon.width or attack.weapon.head_size / 2
    for _, entity in ipairs(EntityGetInRadiusWithTag(x, y, radius + 40, "hittable") or {}) do
        local last_hit = attack.hits[entity]
        local can_hit = last_hit == nil or (attack.again and GameGetFrameNum() - last_hit >= attack.again)
        if (can_hit or is_for_all) and EntityGetFirstComponent(entity, "DamageModelComponent") ~= nil then
            if not is_friend(attack.shooter, entity) then
                table.insert(targets, { entity = entity, box = get_box(entity, width) })
            end
        end
    end
    return targets
end

local function is_boss(entity)
    return EntityHasTag(entity, "boss") or EntityHasTag(entity, "miniboss")
end

-- Whoever owns the enemy moves it. It goes up a bit, or the ground would stop it.
local function throw_back(entity, dx, dy, force)
    if util.do_i_own(entity) and not is_boss(entity) then
        local character_data = EntityGetFirstComponent(entity, "CharacterDataComponent")
        if character_data ~= nil then
            ComponentSetValue2(character_data, "mVelocity", dx * force, dy * force - force * 0.35)
        end
    end
end

-- Hurts everyone near whoever was hit, but never players.
local function send_wave(attack, center, x, y, damage)
    for _, target in ipairs(find_targets(attack, x, y, WAVE_RADIUS, true)) do
        local target_x, target_y = EntityGetTransform(target.entity)
        local dx, dy = target_x - x, target_y - y
        local distance = math.sqrt(dx * dx + dy * dy)
        local is_near = target.entity ~= center and distance <= WAVE_RADIUS
        if is_near and not RaytracePlatforms(x, y, target_x, target_y - 2) then
            dx, dy = dx / math.max(1, distance), dy / math.max(1, distance)
            throw_back(target.entity, dx, dy, WAVE_FORCE)
            EntityInflictDamage(
                target.entity,
                damage,
                "DAMAGE_MELEE",
                "shockwave",
                "NORMAL",
                dx * WAVE_FORCE,
                dy * WAVE_FORCE,
                attack.shooter,
                target_x,
                target_y,
                0
            )
        end
    end
end

-- `strength` is the damage of the hit, elements add a part of it.
local function apply_element(attack, entity, x, y, strength)
    local element = attack.element
    if element == nil then
        return
    end
    local effect = element.game_effect
    if effect ~= nil and GameGetGameEffectCount(entity, effect[2]) == 0 then
        LoadGameEffectEntityTo(entity, effect[1])
    end
    for damage_type, amount in pairs(element.damage or {}) do
        local name = "DAMAGE_" .. string.upper(damage_type)
        EntityInflictDamage(entity, amount * strength, name, "weapon", "NORMAL", 0, 0, attack.shooter, x, y, 0)
    end
    if element.child ~= nil then
        on_hit.add_child(entity, element.child, attack.shooter)
    end
    if element.wave ~= nil then
        x, y = EntityGetTransform(entity)
        y = y - 3
        send_wave(attack, entity, x, y, strength * element.wave)
    end
    if element.spawn ~= nil then
        local spawned = EntityLoad(element.spawn, x, y)
        local who_shot = { name = "projectile_who_shot", value_int = attack.shooter }
        EntityAddComponent2(spawned, "VariableStorageComponent", who_shot)
    end
end

-- Same as below, for what isn't a shot.
local function read_bonus(attack)
    local bonus = attack.bonus
    attack.extra_damage = on_hit.weaken(bonus.damage + bonus.explosion_damage, attack.weapon.base.damage)
    attack.crit = attack.weapon.crit + bonus.crit
end

-- Spells in the other slots of the weapon change its projectile, like the ones of any other wand.
local function read_projectile(attack)
    local projectile = EntityGetFirstComponentIncludingDisabled(attack.projectile, "ProjectileComponent")
    local extra = math.max(0, ComponentGetValue2(projectile, "damage"))
    for _, damage_type in ipairs({ "melee", "slice", "drill", "electricity", "ice", "fire", "holy", "curse" }) do
        local typed = ComponentObjectGetValue2(projectile, "damage_by_type", damage_type) or 0
        extra = extra + math.max(0, typed)
    end
    -- Nothing should explode during the attack, so that part isn't in the projectile.
    attack.extra_damage = on_hit.weaken(extra + attack.bonus.explosion_damage, attack.weapon.base.damage)
        * attack.weapon.level
    attack.crit = attack.weapon.crit + (ComponentObjectGetValue2(projectile, "damage_critical", "chance") or 0)
end

local function hit(attack, entity, x, y, power, angle)
    local weapon, element = attack.weapon, attack.element
    local frame = GameGetFrameNum()
    attack.hits[entity] = frame
    -- The same for everyone who is hit at once.
    if attack.last_hit ~= frame then
        attack.last_hit = frame
        attack.growth = melee.get_multiplier(attack.shooter, weapon)
        melee.on_hit(attack.shooter)
    end
    local growth = attack.growth
    local multiplier, more_crit = on_hit.apply(attack.bonus, entity, attack.shooter)
    local more = 1 + ((element and element.effects.damage) or 0) / 100
    local damage = (weapon.damage * power * more + attack.extra_damage) * growth * multiplier
    local crit = attack.crit + more_crit + ((element and element.effects.crit) or 0)
    if element ~= nil and element.wet_crit ~= nil and GameGetGameEffectCount(entity, "WET") > 0 then
        crit = crit + element.wet_crit
    end
    SetRandomSeed(frame + entity, x + y * 7)
    if Random(1, 100) <= crit then
        damage = damage * CRIT_MULTIPLIER
        EntityLoad(dir .. "spark.xml", x, y)
    end

    local force = weapon.knockback * (1 + ((element and element.knockback) or 0) / 2)
    local dx, dy = math.cos(angle), math.sin(angle)
    if force > 0 then
        throw_back(entity, dx, dy, force)
    end
    local is_charge = weapon.heal ~= nil and attack.projectile ~= nil
    if is_charge and attack.shooter == ctx.my_player.entity and stats.heal(attack.shooter, weapon.heal) then
        EntityLoad(dir .. "heal_spark.xml", x, y)
    end
    apply_element(attack, entity, x, y, weapon.damage * power * growth)
    EntityInflictDamage(
        entity,
        damage,
        weapon.damage_type,
        "weapon",
        "NORMAL",
        dx * force,
        dy * force,
        attack.shooter,
        x,
        y,
        0
    )
    on_hit.trigger(attack.shooter, attack.wand, x, y, angle)
end

-- Nobody is hit through walls. Small steps don't matter, seeing the upper part is enough.
local function can_reach(x, y, target)
    local box = target.box
    local target_x = (box.left + box.right) / 2
    return not RaytracePlatforms(x, y, target_x, (box.top + box.bottom) / 2)
        or not RaytracePlatforms(x, y, target_x, box.top + (box.bottom - box.top) / 4)
end

-- Hits everyone on this line. `power` can be a function that gets who is hit, and where.
local function strike(attack, targets, x1, y1, x2, y2, power, angle)
    for _, target in ipairs(targets) do
        if not target.is_hit and EntityGetIsAlive(target.entity) then
            local entry = get_entry(target.box, x1, y1, x2, y2)
            if entry ~= nil and can_reach(x1, y1, target) then
                target.is_hit = true
                local x, y = x1 + (x2 - x1) * entry, y1 + (y2 - y1) * entry
                local strength = type(power) == "function" and power(target.entity, x, y) or power
                hit(attack, target.entity, x, y, strength, angle)
            end
        end
    end
end

-- Breaks blocks where the weapon hits them. Everyone's game does it, like with holes of other shots.
local function dig(attack, x, y)
    local radius = attack.weapon.dig
    if #attack.holes >= MAX_HOLES then
        if attack.again == nil then
            return
        end
        -- Weapons that stay out as long as the player wants only have to wait a bit.
        table.remove(attack.holes, 1)
    end
    local frame = GameGetFrameNum()
    for _, hole in ipairs(attack.holes) do
        local is_near = (hole.x - x) ^ 2 + (hole.y - y) ^ 2 < radius * radius
        if is_near and (attack.again == nil or frame - hole.frame < attack.again) then
            return
        end
    end
    table.insert(attack.holes, { x = x, y = y, frame = frame })
    local hole = EntityLoad(dir .. "dig.xml", x, y)
    local explosion = EntityGetFirstComponentIncludingDisabled(hole, "ExplosionComponent")
    ComponentObjectSetValue2(explosion, "config_explosion", "explosion_radius", radius)
end

-- Blades end at walls, so there is always enough space for a swing, but nobody behind a wall is hit.
local function get_length(attack, x, y, angle, length)
    local dx, dy = math.cos(angle), math.sin(angle)
    local did_hit, hit_x, hit_y = RaytracePlatforms(x, y, x + dx * length, y + dy * length)
    if did_hit then
        dig(attack, hit_x + dx, hit_y + dy)
        return math.min(length, math.sqrt((hit_x - x) ^ 2 + (hit_y - y) ^ 2) + 2)
    end
    return length
end

---- Enemy shots

local function get_herd(entity)
    local genome = EntityGetFirstComponentIncludingDisabled(entity, "GenomeDataComponent")
    return genome and ComponentGetValue2(genome, "herd_id")
end

-- Swords send shots of enemies back, other heavy weapons destroy them. `half_angle` is half of what is covered.
local function parry(attack, x, y, radius, half_angle)
    local kind = attack.weapon.parry
    if kind == nil then
        return
    end
    for _, entity in ipairs(EntityGetInRadiusWithTag(x, y, radius + 6, "projectile") or {}) do
        local projectile = EntityGetFirstComponentIncludingDisabled(entity, "ProjectileComponent")
        local velocity = EntityGetFirstComponentIncludingDisabled(entity, "VelocityComponent")
        local is_shot = projectile ~= nil and velocity ~= nil and melee.get_weapon(entity) == nil
        if entity ~= attack.projectile and is_shot then
            local shooter = ComponentGetValue2(projectile, "mWhoShot")
            local shot_x, shot_y = EntityGetTransform(entity)
            local angle = math.atan2(shot_y - y, shot_x - x)
            local away = math.abs((angle - attack.angle + math.pi) % TWO_PI - math.pi)
            local is_enemy = shooter ~= 0 and EntityGetIsAlive(shooter) and not is_friend(attack.shooter, shooter)
            if is_enemy and away <= half_angle then
                EntityLoad(dir .. "spark.xml", shot_x, shot_y)
                if kind == "destroy" then
                    EntityKill(entity)
                else
                    local vx, vy = ComponentGetValue2(velocity, "mVelocity")
                    local speed = math.max(250, math.sqrt(vx * vx + vy * vy))
                    local aim_x, aim_y = math.cos(attack.angle), math.sin(attack.angle)
                    ComponentSetValue2(velocity, "mVelocity", aim_x * speed, aim_y * speed)
                    ComponentSetValue2(projectile, "mWhoShot", attack.shooter)
                    local herd = get_herd(attack.shooter)
                    if herd ~= nil then
                        ComponentSetValue2(projectile, "mShooterHerdId", herd)
                    end
                end
            end
        end
    end
end

---- Types of attacks. All of them are called once per frame, and return true when they are over.

-- `from` and `to` are angles from where the player aims.
local function swing(attack, frames, from, to, power)
    local x, y = get_hand(attack.shooter)
    local reach = attack.weapon.reach
    local turn = to > from and 1 or -1
    -- Faster in the middle.
    local function get_angle(frame)
        local progress = math.min(1, frame / frames)
        progress = progress * progress * (3 - 2 * progress)
        return attack.angle + from + (to - from) * progress
    end
    local start, finish = get_angle(attack.frame - 1), get_angle(attack.frame)
    local targets = find_targets(attack, x, y, reach)
    local steps = math.max(1, math.ceil(math.abs(finish - start) / STEP))
    for i = 1, steps do
        local angle = start + (finish - start) * i / steps
        local length = get_length(attack, x, y, angle, reach)
        local tip_x, tip_y = x + math.cos(angle) * length, y + math.sin(angle) * length
        strike(attack, targets, x, y, tip_x, tip_y, power, angle)
        attack.x, attack.y = tip_x, tip_y
    end
    parry(attack, x, y, reach, math.min(math.pi, math.abs(to - from) / 2 + 0.2))
    draw_weapon(attack, x, y, finish, attack.weapon.arm, turn)
    draw_trail(attack, x, y, finish, turn, math.abs(finish - attack.angle - from))
    return attack.frame >= frames
end

-- Goes out and comes back in a straight line, `out`, `stay` and `back` are in frames.
local function poke(attack, out, stay, back, reach, power)
    local x, y = get_hand(attack.shooter)
    local frame = attack.frame
    local extension = 1
    if frame < out then
        extension = frame / out
    elseif frame > out + stay then
        extension = 1 - (frame - out - stay) / back
    end
    local length = get_length(attack, x, y, attack.angle, math.max(6, reach * extension))
    local tip_x, tip_y = x + math.cos(attack.angle) * length, y + math.sin(attack.angle) * length
    if frame <= out + stay then
        strike(attack, find_targets(attack, x, y, reach), x, y, tip_x, tip_y, power, attack.angle)
    end
    attack.x, attack.y = tip_x, tip_y
    -- The picture is moved so that its tip is where the hits are.
    local distance = length - (attack.weapon.reach - attack.weapon.arm)
    draw_weapon(attack, x, y, attack.angle, distance, attack.side)
    return frame >= out + stay + back
end

local function is_facing_away(entity, attack)
    local _, _, _, scale_x = EntityGetTransform(entity)
    return (scale_x >= 0) == (math.cos(attack.angle) >= 0)
end

-- Something that flies: hits between the last position and this one.
local function fly(attack, x, y, power, name)
    local angle = math.atan2(y - attack.y, x - attack.x)
    strike(attack, find_targets(attack, x, y, 10), attack.x, attack.y, x, y, power, angle)
    attack.x, attack.y = x, y
    local part = info.HEADS[name]
    local image = info.get_image("large/" .. name, attack.element)
    local picture = get_picture(attack, "head", image, part, part)
    local scale = attack.weapon.head_size / (part * 2)
    EntitySetTransform(picture, x, y, attack.frame * 0.45 * attack.side, scale, scale)
end

-- Returns true when it's there.
local function fly_back(attack, speed, power, name)
    local x, y = get_hand(attack.shooter)
    local dx, dy = x - attack.x, y - attack.y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance <= speed + 4 then
        return true
    end
    fly(attack, attack.x + dx / distance * speed, attack.y + dy / distance * speed, power, name)
    return false
end

-- Moves to a position, but not into walls. Returns if there was one.
local function move_to(attack, x, y, power, name)
    local did_hit, hit_x, hit_y = RaytracePlatforms(attack.x, attack.y, x, y)
    if did_hit then
        dig(attack, hit_x, hit_y)
        -- Stays a bit in front of it.
        local dx, dy = hit_x - attack.x, hit_y - attack.y
        local distance = math.max(0.01, math.sqrt(dx * dx + dy * dy))
        local part = math.max(0, distance - 2) / distance
        x, y = attack.x + dx * part, attack.y + dy * part
    end
    fly(attack, x, y, power, name)
    return did_hit
end

local function set_state(attack, state)
    attack.state = state
    attack.state_frame = 0
    -- It can hit everyone again.
    attack.hits = {}
end

local function shake_ground(attack, power)
    local x, y = attack.x, attack.y
    EntityLoad(dir .. (power >= 1 and "smash_strong.xml" or "smash.xml"), x, y)
    local hand_x, hand_y = get_hand(attack.shooter)
    -- The tip can be in the ground, or in a wall.
    local distance = math.max(1, math.sqrt((hand_x - x) ^ 2 + (hand_y - y) ^ 2))
    local start_x, start_y = x + (hand_x - x) / distance * 5, y + (hand_y - y) / distance * 5
    local radius = 18 + 22 * power
    for _, target in ipairs(find_targets(attack, x, y, radius)) do
        local target_x, target_y = EntityGetTransform(target.entity)
        local is_near = (target_x - x) ^ 2 + (target_y - y) ^ 2 <= radius * radius
        if is_near and (can_reach(start_x, start_y, target) or can_reach(hand_x, hand_y, target)) then
            local angle = math.atan2(target_y - y, target_x - x)
            hit(attack, target.entity, target_x, target_y, power * attack.weapon.wave, angle)
        end
    end
end

local types = {}

function types.combo(attack)
    local wide = math.rad(80) * attack.side
    if attack.step == 1 then
        return swing(attack, 9, -wide, wide, 1)
    elseif attack.step == 2 then
        return swing(attack, 9, wide, -wide, 1)
    end
    if attack.frame == 1 then
        push_player(attack, attack.angle, 130)
    end
    return poke(attack, 4, 3, 4, attack.weapon.reach * 1.2, 1.6)
end

function types.stab(attack)
    if attack.frame == 1 then
        attack.angle = attack.angle + math.rad(7) * (attack.step - 2)
    end
    return poke(attack, 2, 1, 3, attack.weapon.reach, function(entity)
        return is_facing_away(entity, attack) and attack.weapon.backstab or 1
    end)
end

function types.thrust(attack)
    local hand_x, hand_y = get_hand(attack.shooter)
    local reach = attack.weapon.reach
    return poke(attack, 5, 3, 6, reach, function(entity, x, y)
        local distance = math.sqrt((x - hand_x) ^ 2 + (y - hand_y) ^ 2)
        return distance >= reach * 0.6 and attack.weapon.tip or 1
    end)
end

function types.whirl(attack)
    return swing(attack, 14, -math.pi * attack.side, math.pi * attack.side, 1)
end

function types.smash(attack)
    local full = math.floor(attack.weapon.charge * attack.weapon.pace + 0.5)
    if attack.state == nil then
        local charge = math.min(1, attack.frame / full)
        if is_holding(attack) or attack.frame < 6 then
            block(attack, 3)
            attack.angle = get_aim(attack.shooter)
            attack.side = math.cos(attack.angle) >= 0 and 1 or -1
            local x, y = get_hand(attack.shooter)
            local angle = attack.angle - math.rad(60 + 60 * charge) * attack.side
            draw_weapon(attack, x, y, angle, attack.weapon.arm, attack.side)
            attack.x, attack.y = x, y
            if attack.frame == full then
                EntityLoad(dir .. "spark.xml", x, y - 12)
            end
            return false
        end
        attack.power = 0.35 + 0.65 * charge
        attack.state = "hit"
        attack.frame = 1
        block(attack, attack.weapon.delay)
        stamina.use(attack.shooter, attack.weapon.stamina * attack.power)
    end
    local is_over = swing(attack, 7, -math.rad(110) * attack.side, math.rad(30) * attack.side, attack.power)
    if is_over then
        shake_ground(attack, attack.power)
    end
    return is_over
end

function types.flail(attack)
    local weapon = attack.weapon
    local x, y = get_hand(attack.shooter)
    attack.again = math.floor(HIT_AGAIN * weapon.pace + 0.5)
    block(attack, 3)
    if attack.state == nil then
        if is_holding(attack) or attack.frame < 6 then
            stamina.use(attack.shooter, weapon.stamina)
            local angle = attack.angle + attack.frame * 0.36 * attack.side
            local length = get_length(attack, x, y, angle, weapon.reach)
            fly(attack, x + math.cos(angle) * length, y + math.sin(angle) * length, weapon.spin, "flail_head")
        else
            attack.angle = get_aim(attack.shooter)
            attack.x, attack.y = x, y
            stamina.use(attack.shooter, weapon.throw_stamina)
            set_state(attack, "out")
        end
    end
    if attack.state == "out" then
        local speed = 9
        local next_x = attack.x + math.cos(attack.angle) * speed
        local next_y = attack.y + math.sin(attack.angle) * speed
        local did_hit = move_to(attack, next_x, next_y, 1, "flail_head")
        attack.state_frame = attack.state_frame + 1
        if did_hit or attack.state_frame * speed >= weapon.throw then
            set_state(attack, "back")
        end
    elseif attack.state == "back" and fly_back(attack, 11, weapon.spin, "flail_head") then
        return true
    end
    hide_wand(attack)
    draw_line(attack, "chain", x, y, attack.x, attack.y)
    return false
end

function types.boomerang(attack)
    local weapon = attack.weapon
    block(attack, 3)
    hide_wand(attack)
    if attack.state == nil then
        stamina.use(attack.shooter, weapon.stamina)
        set_state(attack, "out")
    end
    attack.state_frame = attack.state_frame + 1
    if attack.state == "out" then
        -- Slows down until it stops, the sum of all frames is its reach.
        local frames = math.floor(24 * weapon.pace + 0.5)
        local speed = weapon.reach * 2 * (frames - attack.state_frame + 0.5) / (frames * frames)
        local next_x = attack.x + math.cos(attack.angle) * speed
        local next_y = attack.y + math.sin(attack.angle) * speed
        if move_to(attack, next_x, next_y, 1, "boomerang") or attack.state_frame >= frames then
            set_state(attack, "back")
        end
        return false
    end
    -- Like in Terraria, walls don't stop it on the way back.
    return fly_back(attack, math.min(12, 2 + attack.state_frame * 0.6) / weapon.pace, 1, "boomerang")
end

function types.yoyo(attack)
    local weapon = attack.weapon
    local x, y = get_hand(attack.shooter)
    attack.again = math.floor(HIT_AGAIN * weapon.pace + 0.5)
    block(attack, 3)
    hide_wand(attack)
    if attack.state == nil then
        if (is_holding(attack) or attack.frame < 6) and attack.frame < weapon.spin_frames then
            stamina.use(attack.shooter, weapon.stamina)
            local target_x, target_y = get_cursor(attack.shooter)
            local dx, dy = target_x - x, target_y - y
            local far = math.max(1, math.sqrt(dx * dx + dy * dy) / weapon.reach)
            dx, dy = x + dx / far - attack.x, y + dy / far - attack.y
            local slow = math.max(1, math.sqrt(dx * dx + dy * dy) / 7)
            move_to(attack, attack.x + dx / slow, attack.y + dy / slow, 1, "yoyo")
        else
            attack.state = "back"
        end
    end
    if attack.state == "back" and fly_back(attack, 10, 1, "yoyo") then
        block(attack, weapon.delay)
        return true
    end
    draw_line(attack, "string", x, y, attack.x, attack.y)
    return false
end

---- Horses

local function get_character_data(player)
    return EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
end

-- Everyone the horse touches is hit. `turn` is 1 if it runs to the right and -1 if it runs to the left.
local function run_over(attack, x, y, turn, power)
    y = y + HORSE_Y
    local targets = find_targets(attack, x, y, HORSE_FRONT)
    strike(attack, targets, x, y, x + turn * HORSE_FRONT, y, power, attack.angle)
    strike(attack, targets, x, y, x - turn * HORSE_BACK, y, power, attack.angle)
end

local function leave_flame(attack, x, y)
    local last = attack.last_flame
    if last ~= nil and (last.x - x) ^ 2 + (last.y - y) ^ 2 < FLAME_DISTANCE * FLAME_DISTANCE then
        return
    end
    if attack.flames == nil then
        -- All flames of a charge together count as one attack, standing in several of them isn't worse.
        local weapon = setmetatable({ knockback = 0, width = 7 }, { __index = attack.weapon })
        attack.flames = setmetatable({ weapon = weapon, hits = {}, again = FLAME_AGAIN }, { __index = attack })
    end
    attack.last_flame = { x = x, y = y, attack = attack.flames, finish = GameGetFrameNum() + FLAME_FRAMES }
    table.insert(flames, attack.last_flame)
    EntityLoad(dir .. "horses/flame.xml", x, y)
end

local function update_flames()
    if #flames == 0 then
        return
    end
    local left = {}
    for _, flame in ipairs(flames) do
        local attack, x, y = flame.attack, flame.x, flame.y
        if GameGetFrameNum() < flame.finish and EntityGetIsAlive(attack.shooter) then
            table.insert(left, flame)
            strike(attack, find_targets(attack, x, y, 8), x, y - 6, x, y, attack.weapon.flames, -math.pi / 2)
        end
    end
    flames = left
end

-- Only horses that can fly charge up or down.
local function get_charge_angle(weapon, aim)
    if weapon.is_free then
        return aim
    end
    local turn = math.cos(aim) >= 0 and 1 or -1
    local steep = math.atan2(math.sin(aim), math.abs(math.cos(aim)))
    steep = math.max(-MAX_ANGLE_UP, math.min(MAX_ANGLE_DOWN, steep))
    return math.atan2(math.sin(steep), math.cos(steep) * turn)
end

local function protect(player, frames)
    local effect = LoadGameEffectEntityTo(player, dir .. "dash_protection.xml")
    local component = effect and EntityGetFirstComponentIncludingDisabled(effect, "GameEffectComponent")
    if component ~= nil then
        ComponentSetValue2(component, "frames", frames)
    end
end

local function get_trampler(player, wand)
    local attack = tramplers[player]
    if attack == nil or attack.wand ~= wand then
        attack = { shooter = player, wand = wand, hits = {}, holes = {}, pictures = {}, again = TRAMPLE_AGAIN }
        tramplers[player] = attack
    end
    return attack
end

function types.charge(attack)
    local weapon, player = attack.weapon, attack.shooter
    local frames = math.floor(weapon.reach * 60 / weapon.charge_speed + 0.5)
    local x, y = EntityGetTransform(player)
    local is_mine = player == ctx.my_player.entity
    if attack.frame == 1 then
        attack.angle = get_charge_angle(weapon, attack.angle)
        if is_mine then
            protect(player, frames + PROTECTION_FRAMES)
        end
    end
    local dx, dy = math.cos(attack.angle), math.sin(attack.angle)
    local turn = dx >= 0 and 1 or -1
    local is_over = attack.frame >= frames
    if is_mine then
        -- The others see where the player is.
        local character_data = get_character_data(player)
        if character_data ~= nil then
            local speed = weapon.charge_speed * (is_over and SPEED_LEFT or 1)
            ComponentSetValue2(character_data, "mVelocity", dx * speed, dy * speed)
        end
    end

    run_over(attack, x, y, turn, 1)
    -- Two holes above each other, so that the rider fits through.
    for _, height in ipairs({ HORSE_Y - 4, HORSE_Y + 3 }) do
        get_length(attack, x, y + height, attack.angle, HORSE_FRONT + weapon.dig / 2)
    end
    if weapon.flames ~= nil then
        leave_flame(attack, x - turn * 6, y + 2)
    end
    attack.x, attack.y = x + turn * HORSE_FRONT, y + HORSE_Y

    -- Whoever was hit isn't trampled at the same time.
    local trampler = get_trampler(player, attack.wand)
    for entity, frame in pairs(attack.hits) do
        trampler.hits[entity] = frame
    end
    -- It only starts to come back after the charge.
    stamina.use(player, weapon.stamina / frames)
    return is_over
end

-- Returns the angle of the charge of this player, or nil if there is none.
function melee.get_charge(player)
    for _, attack in ipairs(attacks) do
        if attack.shooter == player and attack.weapon.attack == "charge" then
            return attack.angle
        end
    end
end

-- Has to be called on every frame while a horse runs without charging. `state` has its improved `weapon`, its `element`
-- and the `bonus` of its spells.
function melee.trample(player, wand, state, turn)
    local attack = get_trampler(player, wand)
    attack.weapon, attack.element, attack.bonus = state.weapon, state.element, state.bonus
    attack.angle = turn > 0 and 0 or math.pi
    read_bonus(attack)
    local x, y = EntityGetTransform(player)
    run_over(attack, x, y, turn, state.weapon.trample)
end

---- All attacks

local function finish(attack)
    if EntityGetIsAlive(attack.projectile) then
        EntityKill(attack.projectile)
    end
    for _, picture in pairs(attack.pictures) do
        if EntityGetIsAlive(picture) then
            EntityKill(picture)
        end
    end
end

-- Called for every shot of everyone, after spells and perks have changed it.
function melee.on_shot(shooter, projectile)
    local weapon = melee.get_weapon(projectile)
    if weapon == nil then
        return
    end
    local wand = player_fns.get_active_held_item(shooter)
    local is_busy = false
    for _, attack in ipairs(attacks) do
        is_busy = is_busy or (attack.shooter == shooter and weapon.single)
    end
    if wand == nil or wand == 0 or not EntityGetIsAlive(wand) or is_busy then
        EntityKill(projectile)
        return
    end

    local frame = GameGetFrameNum()
    local swing_x, swing_y = get_hand(shooter)
    GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/bullet_disc/create", swing_x, swing_y)
    local fighter = fighters[shooter]
    if fighter == nil or fighter.wand ~= wand or frame - fighter.last > COMBO_FRAMES then
        fighter = { wand = wand, step = 0 }
        fighters[shooter] = fighter
    end
    fighter.last = frame
    fighter.step = fighter.step % 3 + 1

    local held, element = melee.inspect(wand)
    if held ~= weapon then
        -- Somebody has switched to something else already.
        EntityKill(projectile)
        return
    end
    local angle = get_aim(shooter)
    local attack = {
        weapon = melee.get_improved(weapon, wand),
        element = element,
        shooter = shooter,
        wand = wand,
        projectile = projectile,
        step = fighter.step,
        angle = angle,
        -- Swings to the left go the other way around, both start above the head.
        side = math.cos(angle) >= 0 and 1 or -1,
        frame = 0,
        x = swing_x,
        y = swing_y,
        hits = {},
        holes = {},
        pictures = {},
        bonus = on_hit.get_bonus(on_hit.get_spells(wand), shooter),
    }
    read_projectile(attack)
    -- Charges, and the ones that depend on how long the button is held, count it by themselves.
    if not weapon.single and weapon.attack ~= "charge" then
        stamina.use(shooter, attack.weapon.stamina)
    end
    table.insert(attacks, attack)
end

local function update_attack(attack)
    attack.frame = attack.frame + 1
    if not EntityGetIsAlive(attack.shooter) or EntityHasTag(attack.shooter, "ew_notplayer") then
        return true
    end
    local x, y = get_hand(attack.shooter)
    -- The player was teleported.
    if (attack.x - x) ^ 2 + (attack.y - y) ^ 2 > MAX_DISTANCE * MAX_DISTANCE then
        return true
    end
    if attack.frame > MAX_FRAMES and not attack.weapon.holds then
        return true
    end
    local is_over = types[attack.weapon.attack](attack)
    -- Particles and other things that spells have added are at the tip.
    if EntityGetIsAlive(attack.projectile) then
        EntitySetTransform(attack.projectile, attack.x, attack.y)
        local velocity = EntityGetFirstComponentIncludingDisabled(attack.projectile, "VelocityComponent")
        if velocity ~= nil then
            ComponentSetValue2(velocity, "mVelocity", 0, 0)
        end
    end
    return is_over
end

local function update_stamina()
    local player = player_fns.is_my_player_in_control() and ctx.my_player.entity or nil
    local wand = player and player_fns.get_active_held_item(player)
    if wand ~= nil and (wand == 0 or not EntityGetIsAlive(wand) or melee.inspect(wand) == nil) then
        wand = nil
    end
    stamina.update(player, wand)
end

function melee.update()
    local current = attacks
    attacks = {}
    for _, attack in ipairs(current) do
        if update_attack(attack) then
            finish(attack)
        else
            table.insert(attacks, attack)
        end
    end
    update_flames()
    show_wands()
    update_stamina()

    -- It would stay invisible if the game was closed during an attack.
    if GameGetFrameNum() % 60 == 23 then
        for shooter, fighter in pairs(fighters) do
            if not EntityGetIsAlive(shooter) then
                fighters[shooter] = nil
            end
        end
        for shooter, _ in pairs(tramplers) do
            if not EntityGetIsAlive(shooter) then
                tramplers[shooter] = nil
            end
        end
        for _, player_data in pairs(ctx.players) do
            local entity = player_data.entity
            local wand = entity and EntityGetIsAlive(entity) and player_fns.get_active_held_item(entity)
            if wand and wand ~= 0 and hidden[wand] == nil and melee.inspect(wand) ~= nil then
                set_wand_visible(wand, true)
            end
        end
    end
end

return melee
