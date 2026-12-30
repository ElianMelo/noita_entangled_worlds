-- What druids do while they are an animal. Every one has an attack for clicks:
--   bite: two quick bites, then a pounce. All of them bleed, and hurt more when the wolf has run before
--   maul: two swipes, then a slam that sends waves through the ground
--   swoop: flies through everyone to where the player aims, and gets health for it
--   venom: three drops that slow down and poison, what misses becomes a web
--   tongue: pulls the first enemy to the frog, weak ones are eaten
--   drill: digs through the ground as long as the button is held, and hits very fast
--   prowl: claws for enemies that are close, a leap for others
--   roll: bounces off walls, and hits harder every time
-- Another one for the dash button (`abilities`), and something about how it moves all the time (`habits`).
--
-- Works like horse_attacks.lua: melee.lua calls attacks once per frame until they return true, and every game does the
-- ones of all players. Only the player's own game moves them. druid.lua has everything else about animals.

local dir = "mods/quant.ew/files/system/classes/"
local stamina = dofile_once(dir .. "stamina.lua")
local tools = dofile_once(dir .. "attack_tools.lua")

local form_attacks = { types = {}, abilities = {} }
local types = form_attacks.types
local abilities = form_attacks.abilities
local habits = {}

local make_part, add_effect, set_alpha = tools.make_part, tools.add_effect, tools.set_alpha
local move_player, is_mine, set_ride = tools.move_player, tools.is_mine, tools.set_ride
local get_turn, play_sound = tools.get_turn, tools.play_sound
local FEET_Y = tools.FEET_Y

-- The middle of the body is this much above the position of the player.
local BODY_Y = -2
-- In radians, bites and claws also hit this far next to where they go.
local SLASH_SPREAD = math.rad(24)
-- The pictures of them are this long.
local SLASH_PICTURE = 40
local SLASH_FRAMES = 3
-- Everything that adds up in enemies hurts them after this many frames, again and again.
local WOUND_INTERVAL = 30
local TWO_PI = 2 * math.pi

local rpc = net.new_rpc_namespace()

-- player -> what their animal needs all the time: `wand`, `frame` when it was used last, `attack` for hits without a
-- click, and what only some animals have
local states = {}
-- enemy -> name -> `stacks` and `finish`
local wounds = {}
-- player -> `value`, for abilities that end when the player wants
local ends = {}

-- Set by druid.lua. The first one gives an animal a part of its health back, in percent.
form_attacks.restore = function(player, percent) end
form_attacks.reset_ability = function(player, frames) end

---- For all of them

local function get_state(player, wand)
    local state = states[player]
    if state == nil or state.wand ~= wand then
        state = { wand = wand, frame = GameGetFrameNum(), calm_frames = 0, speed = 1 }
        states[player] = state
    end
    return state
end

local function get_controls(player)
    return EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
end

local function is_down(player, ...)
    local controls = get_controls(player)
    for _, button in ipairs({ ... }) do
        if controls ~= nil and ComponentGetValue2(controls, "mButtonDown" .. button) then
            return true
        end
    end
    return false
end

-- Returns where the player wants to go, both are -1, 0 or 1.
local function get_input(player)
    local x = (is_down(player, "Right") and 1 or 0) - (is_down(player, "Left") and 1 or 0)
    local y = (is_down(player, "Down") and 1 or 0) - (is_down(player, "Up", "Jump", "Fly") and 1 or 0)
    return x, y
end

-- Attacks go to where the player aims, but animals can't look straight up.
local function get_pitch(angle)
    return math.atan2(-math.sin(angle), math.abs(math.cos(angle)))
end

local function get_tilt(angle, max)
    return math.max(-max, math.min(max, get_pitch(angle) * 0.6))
end

-- `fn` is called for everyone who was hit, after the hit itself.
local function after_hit(part, fn)
    part.touch = function(self, entity, x, y, power, angle)
        tools.hit(self, entity, x, y, power, angle)
        fn(entity, x, y)
    end
    return part
end

local function add_status(entity, name, file)
    if GameGetGameEffectCount(entity, name) == 0 then
        LoadGameEffectEntityTo(entity, dir .. "forms/" .. file .. ".xml")
    end
end

-- Wounds hurt an enemy a few times after it was hit. More hits make them worse and last longer.
local function add_wound(attack, entity, name, damage_type)
    local kind = attack.weapon[name]
    local all = wounds[entity] or {}
    wounds[entity] = all
    local wound, now = all[name], GameGetFrameNum()
    local is_new = wound == nil or now > wound.finish
    if is_new then
        wound = { stacks = 0 }
        all[name] = wound
    end
    wound.stacks = math.min(kind.max, wound.stacks + 1)
    wound.finish = now + kind.ticks * WOUND_INTERVAL
    if not is_new then
        return
    end
    add_effect(make_part(attack, kind.power), function(effect, part)
        if not EntityGetIsAlive(entity) or GameGetFrameNum() > wound.finish then
            all[name] = nil
            return true
        end
        if effect.frame % WOUND_INTERVAL ~= 0 then
            return false
        end
        local x, y = EntityGetTransform(entity)
        local damage = part.weapon.damage * part.power * wound.stacks
        EntityLoad(dir .. "forms/" .. name .. ".xml", x, y - 3)
        EntityInflictDamage(entity, damage, damage_type, name, "NORMAL", 0, 0, part.shooter, x, y, 0)
        return false
    end)
end

-- Hits everyone within `reach` in this direction, for a few frames. The picture is exactly as long as that.
local function slash(attack, part, picture, x, y, reach, side, is_first)
    local targets = tools.find_targets(part, x, y, reach)
    for i = -1, 1 do
        local angle = part.angle + i * SLASH_SPREAD
        local end_x, end_y = x + math.cos(angle) * reach, y + math.sin(angle) * reach
        tools.strike(part, targets, x, y, end_x, end_y, part.power, part.angle)
    end
    for entity, frame in pairs(part.hits) do
        attack.hits[entity] = frame
    end
    if not is_first then
        return
    end
    tools.get_length(part, x, y, part.angle, reach)
    local swoosh = make_part(attack, 0)
    swoosh.pictures.slash = tools.create_glow(dir .. "forms/" .. picture .. ".png", 0, SLASH_PICTURE / 2, -1.5)
    add_effect(swoosh, function(effect)
        local scale = reach / SLASH_PICTURE
        EntitySetTransform(swoosh.pictures.slash, x, y, part.angle, scale, scale * side)
        set_alpha(swoosh.pictures.slash, 1 - effect.frame / 9)
        return effect.frame >= 8
    end)
end

-- Something that flies to the player's aim and hits everyone on the way. Remembers where it was before, as the others
-- don't see the player at every position.
local function fly_through(attack, part, x, y, power, ahead)
    local dx, dy = math.cos(attack.angle), math.sin(attack.angle)
    local from_x, from_y = part.last_x or x, part.last_y or y
    local to_x, to_y = x + dx * ahead, y + BODY_Y + dy * ahead
    local targets = tools.find_targets(part, x, y, ahead + 20)
    tools.strike(part, targets, from_x, from_y + BODY_Y, to_x, to_y, power, attack.angle)
    part.last_x, part.last_y = x, y
end

-- Returns the enemy that is hit first by a straight line, and how far away it is.
local function find_first(attack, x1, y1, x2, y2)
    local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    local first, first_distance
    for _, target in ipairs(tools.find_targets(attack, x1, y1, length, true)) do
        if tools.is_on_line(target.entity, attack.weapon.width, x1, y1, x2, y2) then
            local x, y = EntityGetTransform(target.entity)
            local distance = math.sqrt((x - x1) ^ 2 + (y - y1) ^ 2)
            if first == nil or distance < first_distance then
                first, first_distance = target.entity, distance
            end
        end
    end
    return first, first_distance
end

local function draw_line(attack, name, x1, y1, x2, y2)
    local line = attack.pictures[name]
    if line == nil or not EntityGetIsAlive(line) then
        line = tools.create_picture(dir .. "forms/" .. name .. ".png", 0, 1.5, -1.4)
        attack.pictures[name] = line
    end
    local length = math.sqrt((x2 - x1) ^ 2 + (y2 - y1) ^ 2)
    EntitySetTransform(line, x1, y1, math.atan2(y2 - y1, x2 - x1), math.max(0.01, length), 1)
end

-- A ring that gets larger until it's as large as what it does.
local function show_ring(attack, name, x, y, radius, frames)
    local part = make_part(attack, 0)
    part.pictures.ring = tools.create_glow(dir .. "forms/" .. name .. ".png", 32, 32, -1.4)
    add_effect(part, function(effect)
        local scale = radius / 32 * math.min(1, effect.frame / frames)
        EntitySetTransform(part.pictures.ring, x, y, 0, scale, scale)
        set_alpha(part.pictures.ring, 1 - effect.frame / (frames + 6))
        return effect.frame >= frames + 5
    end)
end

---- Abilities that end when the player wants

rpc.opts_reliable()
function rpc.end_ability(value)
    local player = ctx.rpc_player_data and ctx.rpc_player_data.entity
    if player ~= nil and type(value) == "number" then
        ends[player] = math.max(0, math.min(1, value))
    end
end

-- Between the frames `first` and `last` a click or the dash button ends it. The player's own game decides that, and how
-- strong the end is (`value`). Returns true when it's over, that's in `attack.value` then.
local function is_ended(attack, first, last, value)
    if not is_mine(attack) then
        local received = ends[attack.shooter]
        if received == nil and attack.frame <= last + 40 then
            return false
        end
        ends[attack.shooter] = nil
        attack.value = received or value
        return true
    end
    local is_clicking = is_down(attack.shooter, "Fire")
    -- The button can still be held from an attack before.
    attack.can_click = attack.can_click or not is_clicking
    local wants_end = attack.wants_end or (attack.can_click and is_clicking)
    if attack.frame < last and (attack.frame < first or not wants_end) and tools.is_held(attack) then
        return false
    end
    attack.value = value
    rpc.end_ability(value)
    return true
end

---- Wolf

-- `state.momentum` is how long it has run without a break, from 0 to 1.
function habits.bite(state, attack, form, dx, dy, is_standing)
    local is_running = math.abs(form.vx) > 1 and (state.run_turn == nil or form.vx * state.run_turn > 0)
    if is_running then
        state.momentum = math.min(1, (state.momentum or 0) + 1 / 90)
        state.run_turn = form.vx > 0 and 1 or -1
    else
        state.momentum = math.max(0, (state.momentum or 0) - 1 / 12)
        if state.momentum == 0 then
            state.run_turn = nil
        end
    end
    -- Not on every frame, see speed.lua.
    state.speed = 1 + form.weapon.sprint * math.floor(state.momentum * 5) / 5
end

function types.bite(attack)
    local weapon, player, frame = attack.weapon, attack.shooter, attack.frame
    if not tools.is_held(attack) then
        return true
    end
    local x, y = EntityGetTransform(player)
    local momentum = tools.read_power(attack, get_state(player, attack.wand).momentum or 0)
    local is_last = attack.step == 3
    local windup = is_last and 6 or 2
    local turn = get_turn(attack.angle)
    attack.x, attack.y = x + math.cos(attack.angle) * weapon.reach, y + math.sin(attack.angle) * weapon.reach
    if frame <= windup then
        attack.angle = tools.get_aim(player)
        set_ride(attack, get_turn(attack.angle), "crouch")
        return false
    end
    if frame == windup + 1 then
        local power = (is_last and weapon.last or 1) * (1 + weapon.rush * momentum)
        attack.part = after_hit(make_part(attack, power), function(entity)
            add_wound(attack, entity, "bleed", "DAMAGE_SLICE")
        end)
        local speed = is_last and 330 or 130
        local up = is_last and math.min(-90, math.sin(attack.angle) * speed) or nil
        move_player(attack, math.cos(attack.angle) * speed, up)
    end
    -- The pounce takes longer, everyone on the way is bitten.
    if frame <= windup + (is_last and 10 or SLASH_FRAMES) then
        slash(attack, attack.part, "jaws", x, y + BODY_Y, weapon.reach, 1, frame == windup + 1)
    end
    set_ride(attack, turn, is_last and "leap" or "attack", get_tilt(attack.angle, 0.6))
    return frame >= windup + (is_last and 14 or 7)
end

-- Runs after enemies near it, and comes back to the druid if there aren't any. Every game moves them by itself.
local function start_spirit_wolf(attack, number)
    local pack = attack.weapon.pack
    local weapon = setmetatable({ width = 4, knockback = 60 }, { __index = attack.weapon })
    local part = after_hit(make_part(attack, pack.power, { weapon = weapon, again = 24 }), function(entity)
        add_wound(attack, entity, "bleed", "DAMAGE_SLICE")
    end)
    local side = number % 2 == 0 and 1 or -1
    local x, y = EntityGetTransform(attack.shooter)
    local turn, fall, speed = get_turn(attack.angle), 0, pack.speed / 60
    local prey
    add_effect(part, function(effect)
        local home_x, home_y = EntityGetTransform(attack.shooter)
        if (home_x - x) ^ 2 + (home_y - y) ^ 2 > 320 ^ 2 then
            x, y, fall = home_x, home_y, 0
        end
        if effect.frame % 10 == 1 then
            prey = nil
            local closest = 170
            for _, target in ipairs(tools.find_targets(part, x, y, 170, true)) do
                local target_x, target_y = EntityGetTransform(target.entity)
                local distance = math.abs(target_x - x) + 1.5 * math.abs(target_y - y)
                if distance < closest then
                    prey, closest = target.entity, distance
                end
            end
        end
        local goal_x, goal_y = home_x + side * 18, home_y
        if prey ~= nil and EntityGetIsAlive(prey) then
            goal_x, goal_y = EntityGetTransform(prey)
        end
        local is_on_ground = fall >= 0 and tools.is_on_ground(x, y)
        local is_there = math.abs(goal_x - x) < 9
        if not is_there then
            turn = goal_x > x and 1 or -1
            if not RaytracePlatforms(x, y - 5, x + turn * (speed + 6), y - 5) then
                x = x + turn * speed
            elseif is_on_ground then
                fall = -5
            end
        end
        if is_on_ground and goal_y < y - 16 and math.abs(goal_x - x) < 50 then
            fall = -5
        end
        fall = math.min(6, fall + 0.3)
        local did_hit, _, ground = RaytracePlatforms(x, y - 8, x, y + FEET_Y + math.max(0, fall))
        if fall >= 0 and did_hit then
            y, fall = ground - FEET_Y, 0
        elseif fall >= 0 or not RaytracePlatforms(x, y - 4, x, y - 10 + fall) then
            y = y + fall
        else
            fall = 0
        end
        part.angle = turn > 0 and 0 or math.pi
        tools.run_over(part, x, y + BODY_Y, turn, part.power, 14, 4)

        local animation = not is_on_ground and "jump" or is_there and "stand" or "run"
        if part.pictures.wolf == nil then
            part.pictures.wolf = EntityLoad(dir .. "forms/spirit.xml", x, y + FEET_Y)
        end
        if part.animation ~= animation then
            part.animation = animation
            tools.set_animation(part.pictures.wolf, animation)
        end
        EntitySetTransform(part.pictures.wolf, x, y + FEET_Y, 0, turn, 1)
        set_alpha(part.pictures.wolf, 0.75 * math.min(1, effect.frame / 10, (pack.frames - effect.frame) / 20))
        return effect.frame >= pack.frames
    end)
end

function abilities.howl(attack)
    local x, y = EntityGetTransform(attack.shooter)
    attack.x, attack.y = x, y
    if attack.frame == 1 then
        play_sound("ocarina/a2", x, y)
    elseif attack.frame == 14 then
        for number = 1, attack.weapon.pack.size do
            start_spirit_wolf(attack, number)
        end
        show_ring(attack, "ring", x, y - 8, 40, 12)
    end
    set_ride(attack, get_turn(attack.angle), "special")
    return attack.frame >= 24 or not tools.is_held(attack)
end

---- Bear

-- Everyone near it is hurt when it lands after a deep fall.
function habits.maul(state, attack, form, dx, dy, is_standing)
    local x, y = EntityGetTransform(attack.shooter)
    if not is_standing then
        state.top = math.min(state.top or y, y)
        return
    end
    local fall = y - (state.top or y)
    state.top = nil
    if fall < 36 then
        return
    end
    local quake = form.weapon.quake
    local power = math.min(1, 0.4 + fall / 150)
    EntityLoad(dir .. "horses/landing.xml", x, y + FEET_Y)
    play_sound("crumbling_earth", x, y)
    local part = make_part(attack, quake.power * power, { angle = -math.pi / 2 })
    show_ring(attack, "dust_ring", x, y + FEET_Y, quake.radius * power, 8)
    tools.hit_around(part, x, y, quake.radius * power, part.power)
end

function types.maul(attack)
    local weapon, player, frame = attack.weapon, attack.shooter, attack.frame
    if not tools.is_held(attack) then
        return true
    end
    local x, y = EntityGetTransform(player)
    local is_last = attack.step == 3
    local windup = is_last and 12 or 7
    attack.x, attack.y = x + math.cos(attack.angle) * weapon.reach, y + math.sin(attack.angle) * weapon.reach
    if frame <= windup then
        attack.angle = tools.get_aim(player)
        set_ride(attack, get_turn(attack.angle), is_last and "special" or "crouch")
        return false
    end
    local turn = get_turn(attack.angle)
    if frame == windup + 1 then
        attack.part = make_part(attack, is_last and weapon.last or 1)
        move_player(attack, math.cos(attack.angle) * 120)
        if is_last then
            EntityLoad(dir .. "horses/landing.xml", x + turn * 12, y + FEET_Y)
            play_sound("crumbling_earth", x, y)
            if tools.is_on_ground(x, y) then
                tools.send_ground_wave(attack, x, y, 1, 1)
                tools.send_ground_wave(attack, x, y, -1, 1)
            end
        end
    end
    if frame <= windup + SLASH_FRAMES + 1 then
        local side = attack.step == 2 and -turn or turn
        slash(attack, attack.part, "claws", x, y + BODY_Y - 3, weapon.reach, side, frame == windup + 1)
    end
    set_ride(attack, turn, "attack")
    return frame >= windup + 12
end

function abilities.roar(attack)
    local roar = attack.weapon.roar
    local x, y = EntityGetTransform(attack.shooter)
    attack.x, attack.y = x, y
    set_ride(attack, get_turn(attack.angle), "special")
    if attack.frame == 10 then
        play_sound("crumbling_earth", x, y)
        EntityLoad(dir .. "horses/landing.xml", x, y + FEET_Y)
        show_ring(attack, "ring", x, y - 6, roar.radius, 14)
        local weapon = setmetatable({ knockback = roar.force }, { __index = attack.weapon })
        local part = make_part(attack, roar.power, { weapon = weapon })
        tools.hit_around(after_hit(part, function(entity)
            add_status(entity, "MOVEMENT_SLOWER", "afraid")
        end), x, y, roar.radius, part.power)
        local state = get_state(attack.shooter, attack.wand)
        state.guard, state.guard_finish = roar.guard, GameGetFrameNum() + roar.frames
        form_attacks.restore(attack.shooter, roar.heal)
    end
    return attack.frame >= 28 or not tools.is_held(attack)
end

---- Bat

-- It never has to stop flying, and falls slowly.
function habits.swoop(state, attack, form, dx, dy, is_standing)
    local character_data = EntityGetFirstComponentIncludingDisabled(attack.shooter, "CharacterDataComponent")
    if is_mine(attack) and character_data ~= nil and not is_standing then
        local _, vy = ComponentGetValue2(character_data, "mVelocity")
        local max = is_down(attack.shooter, "Down") and 260 or 70
        if vy > max then
            move_player(attack, nil, max)
        end
    end
    if not is_standing then
        return "jump"
    end
end

function types.swoop(attack)
    local weapon, player = attack.weapon, attack.shooter
    local x, y = EntityGetTransform(player)
    if attack.frame == 1 then
        attack.touch = function(self, entity, hit_x, hit_y, power, angle)
            tools.hit(self, entity, hit_x, hit_y, power, angle)
            form_attacks.restore(player, weapon.leech)
            attack.has_hit = true
        end
    end
    local is_over = attack.frame >= tools.get_frames(weapon.reach, weapon.charge_speed) or not tools.is_held(attack)
    local speed = weapon.charge_speed * (is_over and 0.4 or 1)
    move_player(attack, math.cos(attack.angle) * speed, math.sin(attack.angle) * speed)
    tools.protect(attack)
    fly_through(attack, attack, x, y, 1, 11)
    tools.break_blocks(attack, x, y - 1, attack.angle, 11)
    attack.x, attack.y = x, y
    set_ride(attack, get_turn(attack.angle), "attack", get_pitch(attack.angle))
    if attack.frame % 2 == 1 then
        EntityLoad(dir .. "forms/dash.xml", x, y + BODY_Y)
    end
    if is_over and not attack.has_hit then
        -- Hits let it dive again at once.
        tools.block(attack, 14)
    end
    return is_over
end

local SCREECH_ANGLE = math.rad(28)
local SCREECH_FRAMES = 14

-- Goes through walls.
function abilities.screech(attack)
    local screech = attack.weapon.screech
    local x, y = EntityGetTransform(attack.shooter)
    attack.x, attack.y = x, y
    set_ride(attack, get_turn(attack.angle), "special")
    if attack.frame == 4 then
        play_sound("bullet_burst_of_air", x, y)
        local start_x, start_y = x, y - 4
        local weapon = setmetatable({ knockback = screech.force }, { __index = attack.weapon })
        local part = make_part(attack, screech.power, { weapon = weapon })
        for number = 1, 3 do
            part.pictures[number] = tools.create_glow(dir .. "forms/sound.png", 0, 20, -1.4)
            EntitySetTransform(part.pictures[number], start_x, start_y, part.angle, 0.01, 0.01)
        end
        add_effect(part, function(effect)
            local front = screech.reach * math.min(1, effect.frame / SCREECH_FRAMES)
            for number, picture in ipairs(part.pictures) do
                local scale = math.max(0.01, (front - (number - 1) * 14) / 40)
                EntitySetTransform(picture, start_x, start_y, part.angle, scale, scale)
                set_alpha(picture, (1 - effect.frame / (SCREECH_FRAMES + 6)) * (1 - number * 0.2))
            end
            for _, target in ipairs(tools.find_targets(part, start_x, start_y, front)) do
                local target_x, target_y = EntityGetTransform(target.entity)
                target_y = target_y - 3
                local angle = math.atan2(target_y - start_y, target_x - start_x)
                local away = math.abs((angle - part.angle + math.pi) % TWO_PI - math.pi)
                local distance = math.sqrt((target_x - start_x) ^ 2 + (target_y - start_y) ^ 2)
                if distance <= front + 6 and (away <= SCREECH_ANGLE or distance < 16) then
                    tools.hit(part, target.entity, target_x, target_y, part.power, angle)
                    add_status(target.entity, "CONFUSION", "confused")
                end
            end
            return effect.frame >= SCREECH_FRAMES + 5
        end)
    end
    return attack.frame >= 16 or not tools.is_held(attack)
end

---- Spider

local CLIMB_DISTANCE = 11
local DIAGONAL = math.sqrt(0.5)
-- Where it looks for walls and ceilings, and edges below it that it's climbing around.
local CLIMB_DIRECTIONS = {
    { -1, 0 },
    { 1, 0 },
    { 0, -1 },
    { -DIAGONAL, -DIAGONAL },
    { DIAGONAL, -DIAGONAL },
    { -DIAGONAL, DIAGONAL, true },
    { DIAGONAL, DIAGONAL, true },
}

-- Returns the direction to the closest wall or ceiling, and how far away it is.
local function find_surface(x, y, is_climbing)
    local best, best_distance
    y = y + BODY_Y
    for _, direction in ipairs(CLIMB_DIRECTIONS) do
        local is_edge = direction[3]
        if not is_edge or is_climbing then
            local end_x, end_y = x + direction[1] * CLIMB_DISTANCE, y + direction[2] * CLIMB_DISTANCE
            local did_hit, hit_x, hit_y = RaytracePlatforms(x, y, end_x, end_y)
            local distance = did_hit and math.sqrt((hit_x - x) ^ 2 + (hit_y - y) ^ 2)
            if distance and (best == nil or distance < best_distance - 0.5) then
                best, best_distance = direction, distance
            end
        end
    end
    return best, best_distance
end

local function turn_to(old, new, part)
    return old + ((new - old + math.pi) % TWO_PI - math.pi) * part
end

function habits.venom(state, attack, form, dx, dy, is_standing)
    local player = attack.shooter
    local x, y = EntityGetTransform(player)
    local surface, distance
    if not is_standing and not state.is_pulled then
        surface, distance = find_surface(x, y, state.is_climbing)
    end
    state.is_climbing = surface ~= nil
    if surface == nil then
        state.rotation = turn_to(state.rotation or 0, 0, 0.3)
        state.hold_x, state.hold_y = nil, nil
        return nil, state.rotation
    end

    -- Its feet are at the wall.
    state.rotation = turn_to(state.rotation or 0, math.atan2(-surface[1], surface[2]), 0.3)
    local along = dx * math.cos(state.rotation) + dy * math.sin(state.rotation)
    if math.abs(along) > 0.3 then
        state.climb_turn = along > 0 and 1 or -1
    end
    if is_mine(attack) then
        local input_x, input_y = get_input(player)
        input_x, input_y = tools.limit(input_x, input_y, 1)
        local speed = form.weapon.climb_speed
        local vx, vy = input_x * speed, input_y * speed
        if input_x == 0 and input_y == 0 then
            -- Falling would move it a bit on every frame.
            state.hold_x, state.hold_y = state.hold_x or x, state.hold_y or y
            vx, vy = (state.hold_x - x) * 12, (state.hold_y - y) * 12
        else
            state.hold_x, state.hold_y = nil, nil
            local is_leaving = input_x * surface[1] + input_y * surface[2] < -0.5
            if distance > 6 and not is_leaving then
                vx, vy = vx + surface[1] * 40, vy + surface[2] * 40
            end
        end
        move_player(attack, vx, vy)
    end
    local animation = dx * dx + dy * dy > 0.1 and "run" or "stand"
    return animation, state.rotation, state.climb_turn
end

local function poison(attack, entity)
    add_status(entity, "MOVEMENT_SLOWER_2X", "webbed")
    add_wound(attack, entity, "venom", "DAMAGE_POISON")
end

local MAX_WEBS = 8

local function leave_web(attack, x, y)
    local state, web = get_state(attack.shooter, attack.wand), attack.weapon.web
    local weapon = setmetatable({ knockback = 0 }, { __index = attack.weapon })
    local part = after_hit(make_part(attack, web.power, { weapon = weapon, again = 40, angle = 0 }), function(entity)
        poison(attack, entity)
    end)
    part.pictures.web = tools.create_picture(dir .. "forms/web.png", 15, 15, 0.7)
    EntitySetTransform(part.pictures.web, x, y, x * 0.7 + y, 1, 1)
    local old = { x = x, y = y }
    state.webs = state.webs or {}
    table.insert(state.webs, old)
    if #state.webs > MAX_WEBS then
        table.remove(state.webs, 1).is_over = true
    end
    add_effect(part, function(effect)
        if effect.frame % 6 == 1 then
            for _, target in ipairs(tools.find_targets(part, x, y, web.radius)) do
                local box = target.box
                local near_x = math.max(box.left, math.min(box.right, x))
                local near_y = math.max(box.top, math.min(box.bottom, y))
                if (near_x - x) ^ 2 + (near_y - y) ^ 2 <= web.radius ^ 2 then
                    part:touch(target.entity, near_x, near_y, part.power, 0)
                end
            end
        end
        set_alpha(part.pictures.web, math.min(0.8, (web.frames - effect.frame) / 40))
        return old.is_over or effect.frame >= web.frames
    end)
end

local DROP_SPEED, DROP_FALL, DROP_FRAMES = 6, 0.08, 55

local function spit(attack, x, y, angle)
    local part = after_hit(make_part(attack, 1, { angle = angle }), function(entity)
        poison(attack, entity)
    end)
    local vx, vy = math.cos(angle) * DROP_SPEED, math.sin(angle) * DROP_SPEED
    part.pictures.drop = tools.create_glow(dir .. "forms/drop.png", 3.5, 2.5, -1.6)
    add_effect(part, function(effect)
        local new_x, new_y = x + vx, y + vy
        local did_hit, hit_x, hit_y = RaytracePlatforms(x, y, new_x, new_y)
        if did_hit then
            new_x, new_y = hit_x, hit_y
        end
        part.angle = math.atan2(vy, vx)
        tools.strike(part, tools.find_targets(part, x, y, 10), x, y, new_x, new_y, part.power, part.angle)
        if next(part.hits) ~= nil then
            EntityLoad(dir .. "forms/venom.xml", new_x, new_y)
            return true
        end
        if did_hit then
            leave_web(attack, hit_x, hit_y)
            return true
        end
        x, y, vy = new_x, new_y, vy + DROP_FALL
        EntitySetTransform(part.pictures.drop, x, y, part.angle, 1, 1)
        return effect.frame >= DROP_FRAMES
    end)
end

function types.venom(attack)
    if not tools.is_held(attack) then
        return true
    end
    local x, y = EntityGetTransform(attack.shooter)
    local turn = get_turn(attack.angle)
    attack.x, attack.y = x, y
    if attack.frame == 3 then
        play_sound("bullet_slime", x, y)
        local mouth_x, mouth_y = x + math.cos(attack.angle) * 6, y + BODY_Y + math.sin(attack.angle) * 6
        for number = -1, 1 do
            spit(attack, mouth_x, mouth_y, attack.angle + number * 0.16)
        end
    end
    set_ride(attack, turn, "attack")
    return attack.frame >= 9
end

local THREAD_SPEED = 30
local THREAD_FRAMES = 50

-- `attack.end_x` and `attack.end_y` are where the thread ends, `attack.prey` is who it's at.
function abilities.thread(attack)
    local weapon, player = attack.weapon, attack.shooter
    local thread = weapon.thread
    local state = get_state(player, attack.wand)
    local x, y = EntityGetTransform(player)
    local start_y = y + BODY_Y
    if attack.frame == 1 then
        play_sound("bullet_arrow", x, y)
        local dx, dy = math.cos(attack.angle), math.sin(attack.angle)
        local did_hit, hit_x, hit_y = RaytracePlatforms(x, start_y, x + dx * thread.reach, start_y + dy * thread.reach)
        attack.end_x, attack.end_y = hit_x, hit_y
        if not did_hit then
            attack.end_x, attack.end_y = x + dx * thread.reach, start_y + dy * thread.reach
        end
        attack.prey = find_first(attack, x, start_y, attack.end_x, attack.end_y)
        attack.has_hold = did_hit or attack.prey ~= nil
        if not attack.has_hold then
            form_attacks.reset_ability(player, 30)
        end
    end
    if attack.prey ~= nil and EntityGetIsAlive(attack.prey) then
        attack.end_x, attack.end_y = EntityGetTransform(attack.prey)
        attack.end_y = attack.end_y - 3
    end
    attack.x, attack.y = x, y
    local dx, dy = attack.end_x - x, attack.end_y - start_y
    local distance = math.max(1, math.sqrt(dx * dx + dy * dy))
    local part = math.min(1, attack.frame * THREAD_SPEED / distance)
    draw_line(attack, "thread", x, start_y, x + dx * part, start_y + dy * part)
    set_ride(attack, dx > 0 and 1 or -1, "leap", get_tilt(math.atan2(dy, dx), 0.8))
    if part < 1 then
        return false
    end
    state.is_pulled = attack.has_hold
    dx, dy = dx / distance, dy / distance
    if attack.prey ~= nil and EntityGetIsAlive(attack.prey) then
        -- Both of them are pulled.
        tools.throw_back(attack.prey, -dx, -dy, 140)
        if distance < 18 then
            local bite = after_hit(make_part(attack, thread.power, { angle = math.atan2(dy, dx) }), function(entity)
                poison(attack, entity)
            end)
            bite:touch(attack.prey, attack.end_x, attack.end_y, thread.power, bite.angle)
            attack.is_over = true
        end
    end
    -- Something can be in the way.
    local is_stuck = attack.last_distance ~= nil and distance > attack.last_distance - 0.5
    attack.stuck_frames = is_stuck and (attack.stuck_frames or 0) + 1 or 0
    attack.last_distance = distance
    local is_over = attack.is_over
        or not attack.has_hold
        or (attack.prey == nil and distance < 11)
        or attack.stuck_frames > 8
        or attack.frame >= THREAD_FRAMES
        or not tools.is_held(attack)
    if attack.has_hold then
        local speed = thread.speed * (is_over and 0.2 or 1)
        move_player(attack, dx * speed, dy * speed)
    end
    if is_over then
        state.is_pulled = false
    end
    return is_over
end

---- Frog

local HOP_FRAMES = 9

-- It can't fly, but jumps again in the air, and stomps whoever it lands on.
function habits.tongue(state, attack, form, dx, dy, is_standing)
    local player = attack.shooter
    local x, y = EntityGetTransform(player)
    local weapon = form.weapon
    local input_x, input_y = get_input(player)
    local is_jumping = input_y < 0
    if is_standing then
        state.air_jumps, state.air_frames = weapon.air_jumps, 0
        state.ground_frames = (state.ground_frames or 0) + 1
        if input_x ~= 0 and not is_jumping and state.ground_frames >= HOP_FRAMES and not form.is_attacking then
            state.ground_frames = 0
            move_player(attack, nil, -105)
        end
    else
        state.ground_frames = 0
        state.air_frames = (state.air_frames or 0) + 1
        local can_jump = (state.air_jumps or 0) > 0 and state.air_frames > 4
        if is_jumping and not state.was_jumping and can_jump then
            state.air_jumps = state.air_jumps - 1
            state.air_frames = 0
            EntityLoad(dir .. "horses/dust.xml", x, y + FEET_Y)
            move_player(attack, input_x ~= 0 and input_x * 110 or nil, -190)
        end
    end
    state.was_jumping = is_jumping

    if not is_standing and dy > 0.8 then
        attack.again = 20
        local below = tools.find_targets(attack, x, y, 16)
        local before = attack.last_hit
        tools.strike(attack, below, x, y - 2, x, y + 9, weapon.stomp, math.pi / 2)
        if attack.last_hit ~= before then
            state.air_jumps = weapon.air_jumps
            EntityLoad(dir .. "horses/dust.xml", x, y + FEET_Y)
            move_player(attack, nil, -230)
        end
    end
end

local TONGUE_OUT, TONGUE_BACK = 5, 7

local function get_health(entity)
    local component = EntityGetFirstComponentIncludingDisabled(entity, "DamageModelComponent")
    return component and ComponentGetValue2(component, "hp") or 0
end

function types.tongue(attack)
    local weapon, frame = attack.weapon, attack.frame - 2
    if not tools.is_held(attack) then
        return true
    end
    local x, y = EntityGetTransform(attack.shooter)
    local turn = get_turn(attack.angle)
    local mouth_x, mouth_y = x + turn * 5, y + BODY_Y
    set_ride(attack, turn, "attack")
    if frame < 1 then
        attack.x, attack.y = mouth_x, mouth_y
        return false
    end
    local extension = frame <= TONGUE_OUT and frame / TONGUE_OUT or 1 - (frame - TONGUE_OUT) / TONGUE_BACK
    extension = extension * (attack.part_out or 1)
    local length = tools.get_length(attack, mouth_x, mouth_y, attack.angle, math.max(3, weapon.reach * extension))
    local dx, dy = math.cos(attack.angle), math.sin(attack.angle)
    local tip_x, tip_y = mouth_x + dx * length, mouth_y + dy * length
    if frame <= TONGUE_OUT and attack.prey == nil then
        -- Also when they are inside of the mouth already.
        local prey, distance = find_first(attack, x, mouth_y, tip_x, tip_y)
        if prey ~= nil and not RaytracePlatforms(x, mouth_y, x + dx * distance, mouth_y + dy * distance) then
            attack.prey = prey
            attack.part_out = math.min(1, math.max(8, distance) / weapon.reach)
            attack.frame = 2 + TONGUE_OUT
            local prey_x, prey_y = EntityGetTransform(prey)
            local was_alive = get_health(prey) > 0
            play_sound("bullet_slime", prey_x, prey_y)
            -- It's pulled to the frog.
            tools.hit(attack, prey, prey_x, prey_y - 3, 1, attack.angle + math.pi)
            if was_alive and (not EntityGetIsAlive(prey) or get_health(prey) <= 0) then
                form_attacks.restore(attack.shooter, weapon.swallow)
                EntityLoad(dir .. "heal_spark.xml", mouth_x, mouth_y)
            end
        end
    end
    draw_line(attack, "tongue", mouth_x, mouth_y, tip_x, tip_y)
    attack.x, attack.y = tip_x, tip_y
    return frame >= TONGUE_OUT + TONGUE_BACK
end

local CLOUD_INTERVAL = 30

function abilities.toxin(attack)
    local cloud = attack.weapon.cloud
    local x, y = EntityGetTransform(attack.shooter)
    attack.x, attack.y = x, y
    if attack.frame == 1 then
        play_sound("cloud", x, y)
        move_player(attack, -math.cos(attack.angle) * 130, -230)
        EntityLoad(dir .. "forms/cloud.xml", x, y - 4)
        local weapon = setmetatable({ knockback = 0, damage_type = "DAMAGE_POISON" }, { __index = attack.weapon })
        local part = make_part(attack, cloud.power, { weapon = weapon, again = CLOUD_INTERVAL - 2 })
        part.pictures.cloud = tools.create_picture(dir .. "forms/cloud.png", 40, 40, -1.1)
        add_effect(part, function(effect)
            if effect.frame % CLOUD_INTERVAL == 1 then
                tools.hit_around(part, x, y - 4, cloud.radius, part.power)
            end
            local size = math.min(1, effect.frame / 12) * cloud.radius / 40 * (1 + 0.03 * math.sin(effect.frame * 0.1))
            EntitySetTransform(part.pictures.cloud, x, y - 4, effect.frame * 0.01, size, size)
            set_alpha(part.pictures.cloud, math.min(0.55, (cloud.frames - effect.frame) / 60))
            return effect.frame >= cloud.frames
        end)
    end
    set_ride(attack, get_turn(attack.angle), "jump")
    return attack.frame >= 8 or not tools.is_held(attack)
end

---- Mole

local DRILL_AGAIN = 7
-- Blocks that are closer than this are dug away.
local DRILL_DISTANCE = 17
-- It keeps moving for this many frames when there is no ground in front of it anymore.
local TUNNEL_FRAMES = 10

function types.drill(attack)
    local weapon, player = attack.weapon, attack.shooter
    if not tools.is_held(attack) or (attack.frame >= 6 and not tools.is_holding(attack)) then
        tools.block(attack, 8)
        return true
    end
    stamina.use(player, weapon.stamina)
    attack.again = DRILL_AGAIN
    -- It can't turn around at once.
    attack.angle = turn_to(attack.angle, tools.get_aim(player), 0.25)
    local x, y = EntityGetTransform(player)
    local dx, dy = math.cos(attack.angle), math.sin(attack.angle)
    local start_y = y + BODY_Y
    -- Tunnels are higher than the mole, their ceiling has to be close enough too.
    local ahead = DRILL_DISTANCE + math.max(0, -dy) * 10
    if RaytracePlatforms(x, start_y, x + dx * ahead, start_y + dy * ahead) then
        attack.tunnel_frames = TUNNEL_FRAMES
        if attack.frame % 5 == 0 then
            EntityLoad(dir .. "horses/dust.xml", x + dx * 9, start_y + dy * 9)
        end
    else
        attack.tunnel_frames = math.max(0, (attack.tunnel_frames or 0) - 1)
    end
    tools.break_blocks(attack, x, y, attack.angle, DRILL_DISTANCE)
    if attack.tunnel_frames > 0 then
        move_player(attack, dx * weapon.tunnel_speed, dy * weapon.tunnel_speed)
    end
    local end_x, end_y = x + dx * weapon.reach, start_y + dy * weapon.reach
    local targets = tools.find_targets(attack, x, start_y, weapon.reach)
    tools.strike(attack, targets, x, start_y, end_x, end_y, 1, attack.angle)
    attack.x, attack.y = end_x, end_y
    set_ride(attack, get_turn(attack.angle), "attack", get_pitch(attack.angle))
    return false
end

-- There has to be something to dig into.
function abilities.burrow(attack)
    local weapon, player = attack.weapon, attack.shooter
    local burrow = weapon.burrow
    local state = get_state(player, attack.wand)
    local x, y = EntityGetTransform(player)
    attack.x, attack.y = x, y
    if attack.frame == 1 then
        ends[player] = nil
        play_sound("crumbling_earth", x, y)
        EntityLoad(dir .. "horses/landing.xml", x, y + FEET_Y)
    end
    if not is_ended(attack, 15, burrow.frames, 1) then
        state.speed = burrow.speed
        tools.protect(attack)
        local ride = set_ride(attack, get_turn(attack.angle), "special", 0, 0)
        ride.is_hidden = true
        local _, _, ground = RaytracePlatforms(x, y, x, y + 40)
        if attack.pictures.mound == nil then
            attack.pictures.mound = tools.create_picture(dir .. "forms/mound.png", 10, 7, 0.5)
        end
        local size = math.min(1, attack.frame / 8) * (1 + 0.12 * math.sin(attack.frame * 0.7))
        EntitySetTransform(attack.pictures.mound, x, ground + 1, 0, 1, size)
        if attack.frame % 6 == 0 then
            EntityLoad(dir .. "horses/dust.xml", x, ground)
        end
        return false
    end

    state.speed = 1
    local thrown = setmetatable({ knockback = 330 }, { __index = weapon })
    local part = make_part(attack, burrow.power, { weapon = thrown, hits = {} })
    play_sound("crumbling_earth", x, y)
    EntityLoad(dir .. "horses/landing.xml", x, y + FEET_Y)
    show_ring(attack, "dust_ring", x, y, burrow.radius, 8)
    tools.hit_around(part, x, y, burrow.radius, part.power)
    move_player(attack, nil, -200)
    tools.block(attack, 12)
    return true
end

---- Panther

local function hide(state, player)
    local effect = state.stealth
    if effect == nil or not EntityGetIsAlive(effect) then
        state.stealth = LoadGameEffectEntityTo(player, dir .. "forms/stealth.xml")
        return
    end
    local component = EntityGetFirstComponentIncludingDisabled(effect, "GameEffectComponent")
    if component ~= nil then
        ComponentSetValue2(component, "frames", 30)
    end
end

local function show(state)
    if state.stealth ~= nil and EntityGetIsAlive(state.stealth) then
        EntityKill(state.stealth)
    end
    state.stealth = nil
end

local WALL_FRAMES = 38

-- It hides after a while without a fight, and runs up walls.
function habits.prowl(state, attack, form, dx, dy, is_standing)
    local player = attack.shooter
    if not is_mine(attack) then
        -- The effect is sent to everyone.
        state.is_hidden = GameGetGameEffectCount(player, "INVISIBILITY") > 0
        return
    end
    if form.is_attacking and state.is_hidden then
        -- This is called before the first frame of the attack.
        state.ambush_frame = GameGetFrameNum()
    end
    state.calm_frames = form.is_attacking and 0 or state.calm_frames + 1
    state.is_hidden = state.calm_frames >= form.weapon.calm
    if state.is_hidden then
        hide(state, player)
    else
        show(state)
    end
    state.speed = state.is_hidden and 1.2 or 1

    if is_standing then
        state.wall_frames = 0
        return
    end
    local x, y = EntityGetTransform(player)
    local input_x = get_input(player)
    local can_run = input_x ~= 0 and (state.wall_frames or 0) < WALL_FRAMES and not form.is_attacking
    if can_run and RaytracePlatforms(x, y - 1, x + input_x * 7, y - 1) then
        state.wall_frames = (state.wall_frames or 0) + 1
        move_player(attack, nil, -165 * (1 - 0.5 * state.wall_frames / WALL_FRAMES))
        return "run", -input_x * math.rad(75), input_x
    end
end

local LEAP_GRAVITY = 700
local LEAP_SPEED = 430

local function start_leap(attack, x, y)
    local cursor_x, cursor_y = tools.get_cursor(attack.shooter)
    local dx, dy = tools.limit(cursor_x - x, cursor_y - y, attack.weapon.leap)
    attack.leap_frames = math.max(12, tools.get_frames(math.sqrt(dx * dx + dy * dy), LEAP_SPEED))
    local seconds = attack.leap_frames / 60
    attack.vx, attack.vy = dx / seconds, dy / seconds - LEAP_GRAVITY * seconds / 2
    stamina.use(attack.shooter, attack.weapon.stamina)
end

function types.prowl(attack)
    local weapon, player, frame = attack.weapon, attack.shooter, attack.frame
    if not tools.is_held(attack) then
        return true
    end
    local x, y = EntityGetTransform(player)
    local state = get_state(player, attack.wand)
    local is_ambush = state.is_hidden or state.ambush_frame == GameGetFrameNum()
    local ambush = tools.read_power(attack, is_ambush and 1 or 0) > 0.5 and weapon.ambush or 1
    local function get_strength(entity, power)
        return power * ambush * (tools.is_facing_away(entity, attack) and weapon.backstab or 1)
    end
    if frame == 1 then
        local cursor_x, cursor_y = tools.get_cursor(player)
        if (cursor_x - x) ^ 2 + (cursor_y - y) ^ 2 > weapon.near ^ 2 then
            start_leap(attack, x, y)
        end
    end
    attack.x, attack.y = x, y
    if attack.vx == nil then
        local turn = get_turn(attack.angle)
        if frame == 1 then
            attack.part = make_part(attack, 1)
            attack.part.power = function(entity)
                return get_strength(entity, 1)
            end
            move_player(attack, math.cos(attack.angle) * 90)
        end
        if frame <= SLASH_FRAMES then
            local side = attack.step == 2 and -turn or turn
            slash(attack, attack.part, "claws", x, y + BODY_Y, weapon.reach, side, frame == 1)
        end
        set_ride(attack, turn, "attack", get_tilt(attack.angle, 0.4))
        return frame >= 8
    end

    attack.angle = math.atan2(attack.vy, attack.vx)
    local is_landing = frame > 5 and attack.vy > 0 and tools.is_on_ground(x, y)
    local is_over = is_landing or frame >= attack.leap_frames
    tools.protect(attack)
    fly_through(attack, attack, x, y, function(entity)
        return get_strength(entity, weapon.leap_power)
    end, 12)
    local share = is_over and 0.35 or 1
    move_player(attack, attack.vx * share, attack.vy * share)
    attack.vy = attack.vy + LEAP_GRAVITY / 60
    set_ride(attack, get_turn(attack.vx), "leap", get_tilt(attack.angle, 0.7))
    return is_over
end

function abilities.vanish(attack)
    local x, y = EntityGetTransform(attack.shooter)
    attack.x, attack.y = x, y
    if attack.frame == 1 then
        play_sound("bullet_burst_of_air", x, y)
        EntityLoad(dir .. "forms/smoke.xml", x, y - 3)
    end
    set_ride(attack, get_turn(attack.angle), "crouch", 0, 0.4)
    if attack.frame >= 6 then
        get_state(attack.shooter, attack.wand).calm_frames = attack.weapon.calm
        return true
    end
    return not tools.is_held(attack)
end

---- Turtle

local BEHIND = math.rad(70)

-- Shots from behind can't get through its shell.
function habits.roll(state, attack, form, dx, dy, is_standing)
    if form.is_attacking then
        return
    end
    local x, y = EntityGetTransform(attack.shooter)
    attack.angle = form.turn > 0 and math.pi or 0
    tools.parry(attack, x, y + BODY_Y, 9, BEHIND)
end

function types.roll(attack)
    local weapon, player = attack.weapon, attack.shooter
    local roll = weapon.roll
    local x, y = EntityGetTransform(player)
    if attack.frame == 1 then
        attack.vx = math.cos(attack.angle) * weapon.charge_speed
        attack.vy = math.sin(attack.angle) * weapon.charge_speed
        -- Straight up or down it would only bounce on the same spot.
        if math.abs(attack.vx) < 90 then
            attack.vx = 90 * get_turn(attack.angle)
        end
        attack.strength, attack.again, attack.rotation = 1, 16, 0
    end
    local turn = attack.vx > 0 and 1 or -1
    if RaytracePlatforms(x, y + BODY_Y, x + turn * 9, y + BODY_Y) then
        attack.angle = turn > 0 and 0 or math.pi
        tools.get_length(attack, x, y + BODY_Y, attack.angle, 10)
        attack.vx, turn = -attack.vx, -turn
        attack.strength = math.min(roll.max, attack.strength * roll.bounce)
        EntityLoad(dir .. "spark.xml", x - turn * 8, y + BODY_Y)
        attack.hits = {}
    end
    attack.vy = math.min(300, attack.vy + 560 / 60)
    if attack.vy > 0 and tools.is_on_ground(x, y) then
        if attack.vy > 110 then
            attack.strength = math.min(roll.max, attack.strength * roll.bounce)
            attack.vy = -attack.vy * 0.65
        else
            attack.vy = 0
        end
    elseif attack.vy < 0 and RaytracePlatforms(x, y - 4, x, y - 13) then
        attack.vy = -attack.vy * 0.65
    end
    local is_over = attack.frame >= roll.frames or not tools.is_held(attack)
    local share = is_over and 0.2 or 1
    move_player(attack, attack.vx * share, attack.vy * share)
    attack.angle = turn > 0 and 0 or math.pi
    tools.run_over(attack, x, y + BODY_Y, turn, attack.strength, 9, 6)
    attack.x, attack.y = x, y
    attack.rotation = attack.rotation + 0.35
    local ride = set_ride(attack, turn, "special")
    ride.guard, ride.spin = roll.guard, attack.rotation
    return is_over
end

-- It can't walk in there.
local SHELL_SPEED = 0.05

function abilities.shell(attack)
    local weapon, player = attack.weapon, attack.shooter
    local shell = weapon.shell
    local x, y = EntityGetTransform(player)
    attack.x, attack.y = x, y
    if attack.frame == 1 then
        ends[player] = nil
        attack.blocked = 0
        attack.weapon = setmetatable({ parry = "reflect" }, { __index = weapon })
        play_sound("bullet_disc", x, y)
    end
    attack.angle = tools.get_aim(player)
    attack.blocked = attack.blocked + tools.parry(attack, x, y + BODY_Y, 14, math.pi)
    local strength = math.min(1, 0.3 + 0.12 * attack.blocked + 0.3 * attack.frame / shell.frames)
    if not is_ended(attack, 20, shell.frames, strength) then
        get_state(player, attack.wand).speed = SHELL_SPEED
        move_player(attack, 0)
        set_ride(attack, attack.side, "special").guard = shell.guard
        return false
    end
    get_state(player, attack.wand).speed = 1
    local radius = shell.radius * (0.5 + 0.5 * attack.value)
    local thrown = setmetatable({ knockback = 300 }, { __index = weapon })
    local part = make_part(attack, shell.power * attack.value, { weapon = thrown, angle = -math.pi / 2 })
    EntityLoad(dir .. "horses/landing.xml", x, y + FEET_Y)
    play_sound("crumbling_earth", x, y)
    show_ring(attack, "ring", x, y + BODY_Y, radius, 10)
    tools.hit_around(part, x, y, radius, part.power)
    tools.block(attack, 12)
    return true
end

---- Used by druid.lua

-- Has to be called on every frame for everyone who is an animal, also during attacks. `form` has the improved `weapon`,
-- its `element` and the `bonus` of its spells. `dx` and `dy` are how far they have moved. Returns the name of the
-- animation, how far the picture is rotated and to which side it looks, all of them only if they aren't the usual ones.
function form_attacks.move(player, wand, form, dx, dy, is_standing)
    local state = get_state(player, wand)
    state.frame = GameGetFrameNum()
    if not form.is_attacking then
        -- Attacks can change it, and they don't always get to their end.
        state.speed = 1
    end
    local habit = habits[form.weapon.attack]
    if habit == nil then
        return
    end
    local attack = state.attack
    if attack == nil then
        attack = { shooter = player, wand = wand, hits = {}, holes = {}, pictures = {} }
        state.attack = attack
    end
    attack.weapon, attack.element, attack.bonus = form.weapon, form.element, form.bonus
    attack.angle = form.turn > 0 and 0 or math.pi
    tools.read_bonus(attack)
    return habit(state, attack, form, dx, dy, is_standing)
end

-- How much faster it is at the moment.
function form_attacks.get_speed(player)
    return states[player] ~= nil and states[player].speed or 1
end

function form_attacks.is_hidden(player)
    return states[player] ~= nil and states[player].is_hidden == true
end

-- Percent less damage, besides what the attack does.
function form_attacks.get_guard(player)
    local state = states[player]
    if state ~= nil and state.guard ~= nil and GameGetFrameNum() <= state.guard_finish then
        return state.guard
    end
    return 0
end

-- Whoever is hurt isn't hidden anymore.
function form_attacks.on_damage(player)
    if states[player] ~= nil then
        states[player].calm_frames = 0
    end
end

-- Returns nil if the ability can be used, or why it can't.
function form_attacks.get_problem(weapon, player)
    local x, y = EntityGetTransform(player)
    if weapon.ability == "burrow" and not tools.is_on_ground(x, y) then
        return "You have to stand on the ground"
    end
end

function form_attacks.update()
    local frame = GameGetFrameNum()
    for player, state in pairs(states) do
        -- They aren't an animal anymore.
        if frame - state.frame > 2 then
            show(state)
            states[player] = nil
        end
    end
    if frame % 60 == 23 then
        for entity, all in pairs(wounds) do
            local is_over = not EntityGetIsAlive(entity)
            for _, wound in pairs(all) do
                is_over = is_over or frame > wound.finish + 60
            end
            if is_over then
                wounds[entity] = nil
            end
        end
        for player, _ in pairs(ends) do
            if not EntityGetIsAlive(player) then
                ends[player] = nil
            end
        end
    end
end

return form_attacks
