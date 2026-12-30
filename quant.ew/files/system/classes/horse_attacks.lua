-- What horses do when their rider clicks. Every breed has its own attack:
--   kick: hits everyone in front with the front hooves, every third one in a row calls a wild herd
--   back_kick: hind legs hit as hard as the movement bar is full, it fills up with every step
--   gallop: runs as long as the button is held and can turn around, hits get stronger with its speed
--   swarm: sends the small winged horses that follow it to the cursor
--   shadow: rides through everyone without hurting them, dark flames burst out of all of them a moment later
--   horn: a short charge, then the horn sends out light that goes through everyone and heals teammates
--   spring: leaps toward the cursor, higher and harder the more its coils are pressed together
--   haunt: a short dash, then all images that it has left behind charge
-- Nothing hurts riders while their horse runs over enemies in an attack. Kicks and the swarm don't protect them.
--
-- melee.lua calls these like the attacks of other weapons, once per frame until they return true. `attack.ride` tells
-- riding.lua how the horse looks meanwhile. What keeps going after that is an effect, it doesn't need the rider.
--
-- Some breeds also do something all the time (`habits`), riding.lua calls that for everyone who rides.

local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")

local dir = "mods/quant.ew/files/system/classes/horses/"
local stamina = dofile_once("mods/quant.ew/files/system/classes/stamina.lua")

local horse_attacks = { types = {} }
local types = horse_attacks.types
local habits = {}

-- Hits and pictures work like in melee.lua, it puts its functions in here.
local tools

-- Where the body is: its middle is this much above the position of the rider. It ends this far in front of them and
-- behind them, together with `width`.
local HORSE_Y = -3
local HORSE_FRONT, HORSE_BACK = 11, 4
-- Hooves are this much below the position of the rider.
local FEET_Y = 3
-- A horse that keeps running through somebody hurts them again after this many frames.
local TRAMPLE_AGAIN = 24
-- Riders are protected for a bit longer than the attack takes. It's renewed all the time, as some attacks take as long
-- as the player wants.
local PROTECTION_FRAMES = 5
local PROTECTION_INTERVAL = 4
-- Steeper charges are only possible for horses that can fly, in radians.
local MAX_ANGLE_UP = math.rad(40)
local MAX_ANGLE_DOWN = math.rad(25)
-- Part of the speed that is left after a charge.
local SPEED_LEFT = 0.35

local WILD_FADE = 10
-- In radians, kicks also hit this far next to where they go.
local KICK_SPREAD = math.rad(28)
local KICK_UP, KICK_DOWN = math.rad(65), math.rad(40)
-- The picture of a kick is this long.
local KICK_PICTURE = 40
local KICK_WINDUP, KICK_FRAMES = 5, 13
local KICK_SPEED = 150
local BACK_KICK_WINDUP, BACK_KICK_FRAMES = 6, 18
-- Weaker kicks don't shake the ground.
local WAVE_POWER = 0.5
local WAVE_SPEED = 5
local WAVE_HEIGHT = 14
local ROCK_DISTANCE = 9
local ROCK_FRAMES = 16
-- After this many frames a galloping horse is as fast as it can be.
local MOMENTUM_FRAMES = 45
local GALLOP_AGAIN = 20
local SWARM_FRAMES = 80
local FOAL_AGAIN = 22
-- They look for enemies this close to the cursor.
local SWARM_RADIUS = 80
local FOAL_ACCELERATION, FOAL_SPEED = 0.6, 6.2
-- After a hit they fly on for this many frames before they turn around.
local FOAL_PASS = 9
local MARK_FRAMES = 36
local BURST_RADIUS = 28
local FLAME_DISTANCE = 9
local FLAME_FRAMES = 110
local FLAME_AGAIN = 30
local FLAME_INTERVAL = 5
local AIM_FRAMES = 8
-- It keeps its head down for this long after that.
local LIGHT_FRAMES = 7
-- How far it lowers its head, and where the tip of the horn is then, from the position of the rider.
local HORN_TILT = math.rad(-26)
local HORN_X, HORN_Y = 24, -12
-- It aims at the cursor if that is at least this far away.
local MIN_CURSOR_DISTANCE = 45
local BEAM_FRAMES = 12
local RAINBOW_FRAMES = 26
-- Coils are pressed together on the ground for this long, then the horse hops.
local COIL_FRAMES, HOP_FRAMES = 8, 13
local HOP_SPEED = 90
-- One round of coils when the horse stands still.
local IDLE_COIL_FRAMES = 60
-- In pixels per second, and per second.
local SPRING_GRAVITY = 900
local SPRING_FRAMES = 32
local MAX_FALL_SPEED = 320
-- Part of the height that a leap with open coils has, and the smallest angle of a leap from the ground.
local OPEN_HEIGHT = 0.28
local SPRING_ANGLE = math.rad(20)
local IMAGE_DISTANCE, DASH_IMAGE_DISTANCE = 30, 18
local IMAGE_FRAMES = 110
local IMAGE_AGAIN = 28
local MAX_IMAGES = 9
-- Images charge this far, one after another.
local HAUNT_FRAMES, HAUNT_SPEED, HAUNT_DELAY = 11, 5, 2
-- In pixels per frame, the same as for running over enemies.
local MOVING_SPEED = 0.7
local TWO_PI = 2 * math.pi

local rpc = net.new_rpc_namespace()

-- What goes on without the rider: `update` is called once per frame until it returns true. `attack` has their hits.
local effects = {}
-- player -> what their horse does when it runs over somebody without attacking
local tramplers = {}
-- player -> what their horse needs all the time: `wand`, `frame` when it was used last, `attack` for hits without a
-- click, and everything that only some breeds have
local states = {}
-- player -> `value` and `frame`, see `read_power`
local powers = {}

local function get_turn(angle)
    return math.cos(angle) >= 0 and 1 or -1
end

local function play_sound(name, x, y)
    GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/" .. name .. "/create", x, y)
end

---- Effects

-- Hits of a part of an attack are counted on their own, so somebody can be hit by several of them. Spells that make
-- hits stronger add as much less as the part is weaker.
local function make_part(attack, power, values)
    -- `touch` belongs only to the attack itself.
    local part = { hits = {}, holes = {}, pictures = {}, power = power, angle = attack.angle, touch = false }
    part.extra_damage = attack.extra_damage * math.min(1, power)
    for name, value in pairs(values or {}) do
        part[name] = value
    end
    return setmetatable(part, { __index = attack })
end

local function add_effect(attack, update)
    table.insert(effects, { attack = attack, update = update, frame = 0 })
end

local function kill_pictures(attack)
    for _, picture in pairs(attack.pictures) do
        if EntityGetIsAlive(picture) then
            EntityKill(picture)
        end
    end
end

local function update_effects()
    local kept = {}
    -- They can add others. Those start in the same frame, as their pictures don't have a position before that.
    while #effects > 0 do
        local current = effects
        effects = {}
        for _, effect in ipairs(current) do
            effect.frame = effect.frame + 1
            if not EntityGetIsAlive(effect.attack.shooter) or effect.update(effect, effect.attack) then
                kill_pictures(effect.attack)
            else
                table.insert(kept, effect)
            end
        end
    end
    effects = kept
end

-- Horses without a rider. Without its lifetime it would stay in the world if the game is closed.
local function create_horse(file, animation, x, y, turn, alpha)
    local horse = EntityLoad(dir .. "wild_horse.xml", x, y)
    local sprite = EntityGetFirstComponentIncludingDisabled(horse, "SpriteComponent")
    ComponentSetValue2(sprite, "image_file", dir .. file .. ".xml")
    ComponentSetValue2(sprite, "rect_animation", animation)
    ComponentSetValue2(sprite, "next_rect_animation", animation)
    ComponentSetValue2(sprite, "alpha", alpha)
    -- Ghosts can be seen in the dark.
    ComponentSetValue2(sprite, "emissive", file == "ghost")
    EntityRefreshSprite(horse, sprite)
    EntitySetTransform(horse, x, y, 0, turn, 1)
    return horse
end

local function set_alpha(entity, alpha)
    for _, sprite in ipairs(EntityGetComponentIncludingDisabled(entity, "SpriteComponent") or {}) do
        ComponentSetValue2(sprite, "alpha", alpha)
    end
end

local function create_picture(name, middle_x, middle_y, z)
    local picture = tools.create_picture(dir .. name .. ".png", middle_x, middle_y, z)
    local sprite = EntityGetFirstComponentIncludingDisabled(picture, "SpriteComponent")
    ComponentSetValue2(sprite, "emissive", true)
    EntityRefreshSprite(picture, sprite)
    return picture
end

---- Riders

local function is_mine(attack)
    return attack.shooter == ctx.my_player.entity
end

-- Only the player's own game moves them, the others see where they are. Speeds that are nil stay the same.
local function move_rider(attack, vx, vy)
    local character_data = EntityGetFirstComponentIncludingDisabled(attack.shooter, "CharacterDataComponent")
    if is_mine(attack) and character_data ~= nil then
        local old_x, old_y = ComponentGetValue2(character_data, "mVelocity")
        ComponentSetValue2(character_data, "mVelocity", vx or old_x, vy or old_y)
    end
end

local function is_riding(attack)
    return player_fns.get_active_held_item(attack.shooter) == attack.wand
end

local function is_on_ground(x, y)
    return (RaytracePlatforms(x, y, x, y + FEET_Y + 4))
end

-- Has to be called on every frame of the attack during which nothing can hurt the rider.
local function protect(attack)
    if not is_mine(attack) or GameGetFrameNum() < (attack.next_protection or 0) then
        return
    end
    attack.next_protection = GameGetFrameNum() + PROTECTION_INTERVAL
    local effect =
        LoadGameEffectEntityTo(attack.shooter, "mods/quant.ew/files/system/classes/dash_protection.xml")
    local component = effect and EntityGetFirstComponentIncludingDisabled(effect, "GameEffectComponent")
    if component ~= nil then
        ComponentSetValue2(component, "frames", PROTECTION_INTERVAL + PROTECTION_FRAMES)
    end
end

rpc.opts_reliable()
function rpc.set_power(power)
    local player = ctx.rpc_player_data and ctx.rpc_player_data.entity
    if player ~= nil and type(power) == "number" then
        powers[player] = { value = math.max(0, math.min(1, power)), frame = GameGetFrameNum() }
    end
end

-- Some attacks depend on something that others only know roughly, like how far somebody has moved. So the player's own
-- game tells them, until that arrives they use their `estimate`. Has to be called on every frame of the attack.
local function read_power(attack, estimate)
    if attack.power == nil then
        attack.power = estimate
        if is_mine(attack) then
            rpc.set_power(estimate)
        end
    end
    local power = powers[attack.shooter]
    if power ~= nil and not is_mine(attack) then
        powers[attack.shooter] = nil
        if GameGetFrameNum() - power.frame < 30 then
            attack.power = power.value
        end
    end
    return attack.power
end

local function get_state(player, wand)
    local state = states[player]
    if state == nil or state.wand ~= wand then
        for _, foal in ipairs(state and state.foals or {}) do
            EntityKill(foal.picture)
        end
        state = { wand = wand, frame = GameGetFrameNum() }
        states[player] = state
    end
    return state
end

-- Everyone the horse touches is hit. `turn` is 1 if it runs to the right and -1 if it runs to the left.
local function run_over(attack, x, y, turn, power)
    y = y + HORSE_Y
    local targets = tools.find_targets(attack, x, y, HORSE_FRONT)
    tools.strike(attack, targets, x, y, x + turn * HORSE_FRONT, y, power, attack.angle)
    tools.strike(attack, targets, x, y, x - turn * HORSE_BACK, y, power, attack.angle)
end

-- Two holes above each other, so that the rider fits through. `length` is how far away they can be.
local function break_blocks(attack, x, y, angle, length)
    -- Holes that are too close to each other count as the same one.
    local distance = math.max(7, attack.weapon.dig + 1)
    for _, height in ipairs({ HORSE_Y + 3 - distance, HORSE_Y + 3 }) do
        tools.get_length(attack, x, y + height, angle, length or HORSE_FRONT + attack.weapon.dig / 2)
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

-- Whoever was hit isn't trampled at the same time.
local function share_hits(attack)
    local trampler = get_trampler(attack.shooter, attack.wand)
    for entity, frame in pairs(attack.hits) do
        trampler.hits[entity] = frame
    end
end

local function get_charge_angle(aim)
    local turn = get_turn(aim)
    local steep = math.atan2(math.sin(aim), math.abs(math.cos(aim)))
    steep = math.max(-MAX_ANGLE_UP, math.min(MAX_ANGLE_DOWN, steep))
    return math.atan2(math.sin(steep), math.cos(steep) * turn)
end

local function get_frames(distance, speed)
    return math.floor(distance * 60 / speed + 0.5)
end

-- Has to be called on every frame of an attack. `tilt` is how far the horse has reared up, in radians.
local function set_ride(attack, turn, animation, tilt, alpha)
    -- Attacks can take longer than `delay` with some parts, the next one starts right after them then.
    tools.block(attack, 3)
    attack.ride = { turn = turn, animation = animation, tilt = tilt or 0, alpha = alpha or 1 }
end

-- A straight line. `share` is the part of the stamina that is used for it. Returns true at the end.
local function charge(attack, frames, power, share)
    local weapon, player = attack.weapon, attack.shooter
    local x, y = EntityGetTransform(player)
    if attack.frame == 1 then
        attack.angle = get_charge_angle(attack.angle)
    end
    local turn = get_turn(attack.angle)
    local is_over = attack.frame >= frames or not is_riding(attack)
    local speed = weapon.charge_speed * (is_over and SPEED_LEFT or 1)
    move_rider(attack, math.cos(attack.angle) * speed, math.sin(attack.angle) * speed)
    protect(attack)
    run_over(attack, x, y, turn, power)
    break_blocks(attack, x, y, attack.angle)
    share_hits(attack)
    attack.x, attack.y = x + turn * HORSE_FRONT, y + HORSE_Y
    set_ride(attack, turn, "charge")
    -- It only starts to come back after the charge.
    stamina.use(player, weapon.stamina * (share or 1) / frames)
    return is_over
end

---- Kicks

-- Hits everyone within `reach` in this direction, and shows how far that is.
local function kick(attack, part, x, y, reach, is_first)
    local targets = tools.find_targets(part, x, y, reach)
    for side = -1, 1 do
        local angle = part.angle + side * KICK_SPREAD
        local end_x, end_y = x + math.cos(angle) * reach, y + math.sin(angle) * reach
        tools.strike(part, targets, x, y, end_x, end_y, part.power, part.angle)
    end
    if not is_first then
        return
    end
    break_blocks(part, x, y - HORSE_Y + 3, part.angle, reach)
    local swoosh = make_part(attack, 0)
    swoosh.pictures.kick = create_picture("kick", 0, 20, -1.5)
    add_effect(swoosh, function(effect)
        local scale = reach / KICK_PICTURE
        EntitySetTransform(swoosh.pictures.kick, x, y, part.angle, scale, scale)
        set_alpha(swoosh.pictures.kick, 1 - effect.frame / 10)
        return effect.frame >= 9
    end)
end

local function get_kick_angle(aim)
    local turn = get_turn(aim)
    local steep = math.atan2(math.sin(aim), math.abs(math.cos(aim)))
    steep = math.max(-KICK_UP, math.min(KICK_DOWN, steep))
    return math.atan2(math.sin(steep), math.cos(steep) * turn)
end

---- Mustang

-- Follows the ground. Returns nil if something is in the way, and otherwise the new position and speed of falling.
local function walk(x, y, turn, speed, fall)
    local new_x = x + turn * speed
    if RaytracePlatforms(x, y - 9, new_x + turn * 5, y - 9) then
        return
    end
    local did_hit, _, ground = RaytracePlatforms(new_x, y - 9, new_x, y + FEET_Y + 6)
    if did_hit then
        return new_x, ground - FEET_Y, 0
    end
    fall = math.min(6, fall + 0.35)
    return new_x, y + fall, fall
end

local function start_wild_horse(attack, number)
    local herd = attack.weapon.herd
    local turn = get_turn(attack.angle)
    local part = make_part(attack, herd.power, { angle = turn > 0 and 0 or math.pi })
    local x, y = EntityGetTransform(attack.shooter)
    -- They come from behind, one after another.
    local speed = herd.speed / 60 * (0.85 + 0.1 * number)
    local left, fall = herd.distance, 0
    add_effect(part, function(effect)
        if effect.frame <= number * 4 then
            return false
        end
        local new_x, new_y, new_fall = walk(x, y, turn, speed, fall)
        left = left - speed
        if new_x == nil or left <= 0 then
            EntityLoad(dir .. "dust.xml", x, y + FEET_Y)
            return true
        end
        x, y, fall = new_x, new_y, new_fall
        if part.pictures.horse == nil then
            part.pictures.horse = create_horse("mustang", "charge", x, y, turn, 0.6)
        end
        EntitySetTransform(part.pictures.horse, x, y + FEET_Y, 0, turn, 1)
        set_alpha(part.pictures.horse, 0.6 * math.min(1, left / speed / WILD_FADE))
        run_over(part, x, y, turn, part.power)
        return false
    end)
end

function types.kick(attack)
    local weapon, player, frame = attack.weapon, attack.shooter, attack.frame
    if not is_riding(attack) then
        return true
    end
    local x, y = EntityGetTransform(player)
    if frame <= KICK_WINDUP then
        attack.angle = get_kick_angle(tools.get_aim(player))
        attack.x, attack.y = x, y
        set_ride(attack, get_turn(attack.angle), "rear", math.rad(32) * frame / KICK_WINDUP)
        return false
    end
    local turn = get_turn(attack.angle)
    if frame == KICK_WINDUP + 1 then
        local is_last = attack.step == 3
        attack.part = make_part(attack, is_last and weapon.last or 1)
        stamina.use(player, weapon.stamina)
        if is_last then
            for number = 1, weapon.herd.size do
                start_wild_horse(attack, number)
            end
        end
    end
    if frame <= KICK_WINDUP + 4 then
        kick(attack, attack.part, x, y + HORSE_Y - 3, weapon.reach, frame == KICK_WINDUP + 1)
        move_rider(attack, turn * KICK_SPEED)
        for entity, hit_frame in pairs(attack.part.hits) do
            attack.hits[entity] = hit_frame
        end
        share_hits(attack)
    end
    attack.x, attack.y = x + math.cos(attack.angle) * weapon.reach, y + math.sin(attack.angle) * weapon.reach
    set_ride(attack, turn, "strike", math.rad(-8))
    return frame >= KICK_FRAMES
end

---- Draft horse

local function raise_rock(attack, x, ground, height)
    local part = make_part(attack, 0)
    part.pictures.rock = tools.create_picture(dir .. "rock.png", 5, 12, -1.2)
    EntityLoad(dir .. "dust.xml", x, ground)
    add_effect(part, function(effect)
        local size = math.sin(math.min(1, effect.frame / ROCK_FRAMES) * math.pi)
        EntitySetTransform(part.pictures.rock, x, ground + 1, 0, 1, math.max(0.05, size * height))
        return effect.frame >= ROCK_FRAMES
    end)
end

-- Only hits who stands on the ground, and ends where that does.
local function send_ground_wave(attack, x, y, turn, power)
    local part = make_part(attack, power * attack.weapon.wave, { angle = -math.pi / 2 + turn * math.rad(25) })
    local left, until_rock = attack.weapon.reach * attack.weapon.wave_distance * power, ROCK_DISTANCE
    add_effect(part, function()
        local new_x, new_y, fall = walk(x, y, turn, WAVE_SPEED, 0)
        left = left - WAVE_SPEED
        if new_x == nil or fall > 0 or left <= 0 then
            return true
        end
        local targets = tools.find_targets(part, new_x, new_y, WAVE_HEIGHT)
        local ground = new_y + FEET_Y
        tools.strike(part, targets, x, ground - 2, new_x, ground - 2, part.power, part.angle)
        tools.strike(part, targets, new_x, ground - 2, new_x, ground - WAVE_HEIGHT, part.power, part.angle)
        x, y = new_x, new_y
        until_rock = until_rock - WAVE_SPEED
        if until_rock <= 0 then
            until_rock = until_rock + ROCK_DISTANCE
            raise_rock(attack, x, ground, 0.5 + 0.5 * power)
        end
        return false
    end)
end

-- `state.movement` is how full the bar is, from 0 to 1.
function habits.back_kick(state, attack, rider, dx, dy)
    local moved = math.sqrt(dx * dx + dy * dy)
    state.movement = math.min(1, (state.movement or 0) + moved / (rider.weapon.fill * rider.weapon.pace))
    if state.movement == 1 and not state.is_full then
        local x, y = EntityGetTransform(attack.shooter)
        EntityLoad("mods/quant.ew/files/system/classes/spark.xml", x, y - 12)
    end
    state.is_full = state.movement == 1
    if is_mine(attack) then
        stamina.show_bar(state.movement, state.is_full and "full" or "movement")
    end
end

function types.back_kick(attack)
    local weapon, player, frame = attack.weapon, attack.shooter, attack.frame
    if not is_riding(attack) then
        return true
    end
    local state = get_state(player, attack.wand)
    local power = read_power(attack, state.movement or 0)
    local x, y = EntityGetTransform(player)
    if frame == 1 then
        state.movement = 0
        stamina.use(player, weapon.stamina)
    end
    if frame <= BACK_KICK_WINDUP then
        attack.angle = get_kick_angle(tools.get_aim(player))
    end
    -- It turns its back to them.
    local turn = get_turn(attack.angle)
    attack.x, attack.y = x, y
    if frame <= BACK_KICK_WINDUP then
        set_ride(attack, -turn, "stand", math.rad(-8) * frame / BACK_KICK_WINDUP)
        return false
    end
    if frame == BACK_KICK_WINDUP + 1 then
        local knockback = weapon.knockback * (0.35 + 0.65 * power)
        attack.part = make_part(attack, weapon.weak + (1 - weapon.weak) * power, {
            weapon = setmetatable({ knockback = knockback }, { __index = weapon }),
        })
        if power >= WAVE_POWER and is_on_ground(x, y) then
            send_ground_wave(attack, x, y, turn, power)
            EntityLoad(dir .. "landing.xml", x + turn * 14, y + FEET_Y)
            play_sound("crumbling_earth", x, y)
        end
    end
    if frame <= BACK_KICK_WINDUP + 4 then
        local reach = weapon.reach * (0.7 + 0.3 * power)
        kick(attack, attack.part, x, y + HORSE_Y - 3, reach, frame == BACK_KICK_WINDUP + 1)
        for entity, hit_frame in pairs(attack.part.hits) do
            attack.hits[entity] = hit_frame
        end
        share_hits(attack)
    end
    set_ride(attack, -turn, "kick", math.rad(-20))
    return frame >= BACK_KICK_FRAMES
end

---- Racehorse

local function leave_afterimage(attack, x, y, turn, momentum)
    local picture = EntityLoad(dir .. "afterimage.xml", x, y + FEET_Y)
    local sprite = EntityGetFirstComponentIncludingDisabled(picture, "SpriteComponent")
    ComponentSetValue2(sprite, "image_file", dir .. attack.weapon.file .. ".xml")
    ComponentSetValue2(sprite, "alpha", 0.45 * momentum)
    EntityRefreshSprite(picture, sprite)
    EntitySetTransform(picture, x, y + FEET_Y, 0, turn, 1)
end

function types.gallop(attack)
    local weapon, player = attack.weapon, attack.shooter
    local frames = get_frames(weapon.reach, weapon.charge_speed)
    local x, y = EntityGetTransform(player)
    local aim = tools.get_aim(player)
    if attack.frame == 1 then
        attack.turn, attack.momentum, attack.stuck, attack.again = get_turn(aim), 0, 0, GALLOP_AGAIN
    elseif get_turn(aim) ~= attack.turn and math.abs(math.cos(aim)) > 0.25 then
        attack.turn = -attack.turn
        attack.momentum = attack.momentum * 0.4
    end
    local turn = attack.turn
    attack.angle = turn > 0 and 0 or math.pi
    attack.momentum = math.min(1, attack.momentum + 1 / MOMENTUM_FRAMES)
    -- A wall that is too hard stops it. Positions of the others don't change on every frame.
    local is_stuck = is_mine(attack) and math.abs(x - (attack.last_x or x + 9)) < 1
    attack.stuck = is_stuck and attack.stuck + 1 or 0
    attack.last_x = x
    local is_released = not tools.is_holding(attack) and attack.frame >= 6
    if is_released or attack.frame >= frames or attack.stuck > 8 or not is_riding(attack) then
        tools.block(attack, weapon.delay)
        move_rider(attack, turn * weapon.charge_speed * SPEED_LEFT * attack.momentum)
        return true
    end

    local speed = weapon.charge_speed * (0.55 + 0.45 * attack.momentum)
    local is_steep = RaytracePlatforms(x, y + 1, x + turn * 9, y + 1)
        and not RaytracePlatforms(x, y - 12, x + turn * 9, y - 12)
    -- Otherwise it falls like always, and can jump.
    move_rider(attack, turn * speed, is_steep and -speed * 0.7 or nil)
    protect(attack)
    run_over(attack, x, y, turn, weapon.slow + (weapon.fast - weapon.slow) * attack.momentum)
    break_blocks(attack, x, y, attack.angle)
    share_hits(attack)
    if attack.frame % 3 == 0 and attack.momentum > 0.4 then
        leave_afterimage(attack, x, y, turn, attack.momentum)
    end
    attack.x, attack.y = x + turn * HORSE_FRONT, y + HORSE_Y
    set_ride(attack, turn, "charge")
    stamina.use(player, weapon.stamina / frames)
    return false
end

---- Pegasus

-- Enemies near the cursor, the closest ones first.
local function find_swarm_targets(attack, x, y)
    local targets = {}
    for _, target in ipairs(tools.find_targets(attack, x, y, SWARM_RADIUS)) do
        target.x = (target.box.left + target.box.right) / 2
        target.y = (target.box.top + target.box.bottom) / 2
        target.distance = math.sqrt((target.x - x) ^ 2 + (target.y - y) ^ 2)
        if target.distance <= SWARM_RADIUS then
            table.insert(targets, target)
        end
    end
    table.sort(targets, function(a, b)
        return a.distance < b.distance
    end)
    return targets
end

local function limit(x, y, max)
    local length = math.sqrt(x * x + y * y)
    if length > max then
        return x / length * max, y / length * max
    end
    return x, y
end

-- Where the swarm goes. It doesn't get further away from its rider than the reach.
local function update_order(state, x, y, player)
    local order = state.order
    if order == nil or GameGetFrameNum() > order.last_frame then
        state.order = nil
        return
    end
    local cursor_x, cursor_y = tools.get_cursor(player)
    local dx, dy = limit(cursor_x - x, cursor_y - y, order.attack.weapon.reach)
    order.x, order.y = x + dx, y + dy
    if order.targets == nil or GameGetFrameNum() % 5 == 0 then
        order.targets = find_swarm_targets(order.attack, order.x, order.y)
    end
    return order
end

local function fly_home(foal, number, size, x, y)
    local frame = GameGetFrameNum()
    local home_x = x + (number - (size + 1) / 2) * 14
    local home_y = y - 27 - 6 * (number % 2) + 3 * math.sin(frame * 0.09 + number * 1.7)
    if (home_x - foal.x) ^ 2 + (home_y - foal.y) ^ 2 > 400 ^ 2 then
        foal.x, foal.y, foal.vx, foal.vy = home_x, home_y, 0, 0
    end
    -- They don't get stuck behind walls, only attacks are stopped by them.
    foal.vx = foal.vx * 0.8 + (home_x - foal.x) * 0.045
    foal.vy = foal.vy * 0.8 + (home_y - foal.y) * 0.045
    foal.vx, foal.vy = limit(foal.vx, foal.vy, FOAL_SPEED * 1.5)
    foal.x, foal.y = foal.x + foal.vx, foal.y + foal.vy
end

local function fly_to_target(foal, number, order)
    local target = #order.targets > 0 and order.targets[(number - 1) % #order.targets + 1] or order
    local part, frame = foal.part, GameGetFrameNum()
    if part.last_hit == nil or frame - part.last_hit > FOAL_PASS then
        local dx, dy = limit(target.x - foal.x, target.y - foal.y, FOAL_ACCELERATION)
        -- They come from different sides, and don't fly in circles around somebody.
        foal.vx = foal.vx * 0.95 + dx + math.sin(frame * 0.13 + number * 2.1) * 0.12
        foal.vy = foal.vy * 0.95 + dy + math.cos(frame * 0.11 + number * 1.3) * 0.12
    end
    foal.vx, foal.vy = limit(foal.vx, foal.vy, FOAL_SPEED)
    local new_x, new_y = foal.x + foal.vx, foal.y + foal.vy
    if RaytracePlatforms(foal.x, foal.y, new_x, new_y) then
        foal.vx, foal.vy = -foal.vx * 0.5, -foal.vy * 0.5
        return
    end
    part.angle = math.atan2(foal.vy, foal.vx)
    local targets = tools.find_targets(part, foal.x, foal.y, 10)
    tools.strike(part, targets, foal.x, foal.y, new_x, new_y, part.power, part.angle)
    foal.x, foal.y = new_x, new_y
end

-- Flying takes less energy.
local function save_energy(state, attack, glide)
    local character_data = EntityGetFirstComponentIncludingDisabled(attack.shooter, "CharacterDataComponent")
    if not is_mine(attack) or character_data == nil then
        return
    end
    local left = ComponentGetValue2(character_data, "mFlyingTimeLeft")
    -- It's in seconds, larger changes come from something else.
    local used = (state.flying_left or left) - left
    if used > 0 and used < 0.1 then
        left = left + used * glide
        ComponentSetValue2(character_data, "mFlyingTimeLeft", left)
    end
    state.flying_left = left
end

function habits.swarm(state, attack, rider)
    local x, y = EntityGetTransform(attack.shooter)
    local size = rider.weapon.foals.size
    save_energy(state, attack, rider.weapon.glide)
    state.foals = state.foals or {}
    local order = update_order(state, x, y, attack.shooter)
    for number = 1, size do
        local foal = state.foals[number]
        if foal == nil then
            foal = { x = x, y = y - 10, vx = 0, vy = 0, turn = rider.turn }
            state.foals[number] = foal
        end
        if order ~= nil then
            if foal.order ~= order then
                foal.order = order
                local weapon = setmetatable({ width = 4, knockback = 30 }, { __index = order.attack.weapon })
                foal.part = make_part(order.attack, weapon.foals.power, { weapon = weapon, again = FOAL_AGAIN })
            end
            fly_to_target(foal, number, order)
        else
            fly_home(foal, number, size, x, y)
        end
        if foal.picture == nil or not EntityGetIsAlive(foal.picture) then
            foal.picture = create_horse("foal", "fly", foal.x, foal.y, 1, 1)
        end
        if math.abs(foal.vx) > 0.6 then
            foal.turn = foal.vx > 0 and 1 or -1
        end
        local tilt = math.max(-0.5, math.min(0.5, foal.vy * 0.08)) * foal.turn
        EntitySetTransform(foal.picture, foal.x, foal.y, tilt, foal.turn, 1)
    end
end

function types.swarm(attack)
    local state = get_state(attack.shooter, attack.wand)
    stamina.use(attack.shooter, attack.weapon.stamina)
    play_sound("bullet_disc", attack.x, attack.y)
    state.order = { attack = attack, last_frame = GameGetFrameNum() + SWARM_FRAMES }
    -- The rider can do whatever they want meanwhile.
    return true
end

---- Nightmare

-- All flames of an attack together count as one, standing in several of them isn't worse.
local function get_flames(attack)
    if attack.flames == nil then
        local weapon = setmetatable({ knockback = 0, width = 7 }, { __index = attack.weapon })
        attack.flames = make_part(attack, attack.weapon.flames, {
            weapon = weapon,
            again = FLAME_AGAIN,
            angle = -math.pi / 2,
        })
    end
    return attack.flames
end

local function leave_flame(attack, x, y)
    local last = attack.last_flame
    if last ~= nil and (last.x - x) ^ 2 + (last.y - y) ^ 2 < FLAME_DISTANCE * FLAME_DISTANCE then
        return
    end
    attack.last_flame = { x = x, y = y }
    local part = get_flames(attack)
    EntityLoad(dir .. "flame.xml", x, y)
    add_effect(part, function(effect)
        -- There can be a lot of them, and they only hurt somebody once in a while anyway.
        if effect.frame % FLAME_INTERVAL == 1 then
            tools.strike(part, tools.find_targets(part, x, y, 8), x, y - 6, x, y, part.power, part.angle)
        end
        return effect.frame >= FLAME_FRAMES
    end)
end

-- It bursts even if somebody else has killed them before.
local function mark(attack, entity)
    local part = make_part(attack, 1, { angle = -math.pi / 2 })
    local x, y = EntityGetTransform(entity)
    part.pictures.mark = create_picture("mark", 4.5, 4.5, -1.7)
    add_effect(part, function(effect)
        local is_alive = EntityGetIsAlive(entity)
        if is_alive then
            x, y = EntityGetTransform(entity)
        end
        local size = 1 + 0.5 * effect.frame / MARK_FRAMES
        EntitySetTransform(part.pictures.mark, x, y - 20, effect.frame * 0.12, size, size)
        if effect.frame < MARK_FRAMES then
            return false
        end
        EntityLoad(dir .. "burst.xml", x, y - 4)
        play_sound("bullet_fire_heavy", x, y)
        if is_alive then
            tools.hit(part, entity, x, y - 4, part.power, part.angle)
        end
        tools.hit_around(part, x, y - 4, BURST_RADIUS, attack.weapon.burst)
        leave_flame(attack, x, y + 2)
        return true
    end)
end

function types.shadow(attack)
    local weapon = attack.weapon
    if attack.frame == 1 then
        attack.angle = get_charge_angle(attack.angle)
        attack.touch = function(_, entity)
            attack.hits[entity] = GameGetFrameNum()
            mark(attack, entity)
        end
    end
    local is_over = charge(attack, get_frames(weapon.reach, weapon.charge_speed), 1)
    local x, y = EntityGetTransform(attack.shooter)
    set_ride(attack, get_turn(attack.angle), "charge", 0, 0.3)
    EntityLoad(dir .. "shadow.xml", x, y + HORSE_Y)
    leave_flame(attack, x - get_turn(attack.angle) * 6, y + 2)
    return is_over
end

---- Unicorn

-- Every game heals its own player.
local function heal_teammate(part, x1, y1, x2, y2)
    local player = ctx.my_player.entity
    if part.has_healed or player == part.shooter or player == nil or not EntityGetIsAlive(player) then
        return
    end
    if not EntityHasTag(player, "ew_notplayer") and tools.is_on_line(player, part.weapon.width, x1, y1, x2, y2) then
        part.has_healed = true
        if stats.heal(player, part.weapon.heal_others) then
            local x, y = EntityGetTransform(player)
            EntityLoad("mods/quant.ew/files/system/classes/heal_spark.xml", x, y - 4)
        end
    end
end

local function send_light(attack, rider_x, rider_y, turn)
    local x, y = rider_x + turn * HORN_X, rider_y + HORN_Y
    local weapon = setmetatable({ width = 5 }, { __index = attack.weapon })
    local part = make_part(attack, 1, { weapon = weapon })
    local cursor_x, cursor_y = tools.get_cursor(attack.shooter)
    if (cursor_x - rider_x) ^ 2 + (cursor_y - rider_y) ^ 2 > MIN_CURSOR_DISTANCE * MIN_CURSOR_DISTANCE then
        part.angle = math.atan2(cursor_y - y, cursor_x - x)
    end
    local dx, dy = math.cos(part.angle), math.sin(part.angle)
    local length = weapon.reach
    local did_hit, hit_x, hit_y = RaytracePlatforms(x, y, x + dx * length, y + dy * length)
    if RaytracePlatforms(rider_x, y, x, y) then
        -- There is a wall between the rider and the tip of the horn.
        length = 4
    elseif did_hit then
        length = math.max(4, math.sqrt((hit_x - x) ^ 2 + (hit_y - y) ^ 2))
    end
    local end_x, end_y = x + dx * length, y + dy * length
    part.pictures.beam = create_picture("beam", 0, 5.5, -1.7)
    EntityLoad("mods/quant.ew/files/system/classes/spark.xml", end_x, end_y)
    play_sound("bullet_laser", x, y)
    add_effect(part, function(effect)
        if effect.frame <= 5 then
            local targets = tools.find_targets(part, x, y, length)
            tools.strike(part, targets, x, y, end_x, end_y, part.power, part.angle)
            -- Between the rider and the horn.
            tools.strike(part, targets, rider_x, y, x, y, part.power, part.angle)
            heal_teammate(part, x, y, end_x, end_y)
        end
        local left = 1 - (effect.frame - 1) / BEAM_FRAMES
        EntitySetTransform(part.pictures.beam, x, y, part.angle, length, math.max(0.1, left))
        return effect.frame >= BEAM_FRAMES
    end)
end

-- Stays where the horse has charged, and fades.
local function leave_rainbow(attack)
    local part = make_part(attack, 0)
    local start_x, start_y = EntityGetTransform(attack.shooter)
    local x, y = start_x, start_y
    part.pictures.rainbow = create_picture("rainbow", 0, 6, 0.6)
    add_effect(part, function(effect)
        if attack.state == nil then
            x, y = EntityGetTransform(attack.shooter)
        end
        local length = math.sqrt((x - start_x) ^ 2 + (y - start_y) ^ 2)
        local angle = math.atan2(y - start_y, x - start_x)
        -- The colors are in the same order in both directions.
        local flip = get_turn(angle)
        EntitySetTransform(part.pictures.rainbow, start_x, start_y - 2, angle, math.max(0.01, length), flip)
        set_alpha(part.pictures.rainbow, 0.7 * math.min(1, (RAINBOW_FRAMES - effect.frame) / 14))
        return effect.frame >= RAINBOW_FRAMES
    end)
end

function types.horn(attack)
    local weapon = attack.weapon
    if attack.state == nil then
        if attack.frame == 1 then
            leave_rainbow(attack)
        end
        if charge(attack, get_frames(weapon.reach * weapon.run_up, weapon.charge_speed), weapon.contact) then
            attack.state = "aim"
            attack.frame = 0
        end
        return not is_riding(attack)
    end
    -- It doesn't turn around anymore when the light is there.
    attack.angle = attack.light_angle or tools.get_aim(attack.shooter)
    local x, y = EntityGetTransform(attack.shooter)
    local turn = get_turn(attack.angle)
    move_rider(attack, 0)
    protect(attack)
    attack.x, attack.y = x + turn * HORN_X, y + HORN_Y
    set_ride(attack, turn, "stand", HORN_TILT)
    if attack.frame == AIM_FRAMES and is_riding(attack) then
        attack.light_angle = attack.angle
        send_light(attack, x, y, turn)
    end
    return attack.frame >= AIM_FRAMES + LIGHT_FRAMES or not is_riding(attack)
end

---- Coil horse

-- `state.density` is how much the coils are pressed together, from 0 to 1.
function habits.spring(state, attack, rider, dx, dy, is_standing)
    -- The ground is still close right after a hop.
    local is_hopping = GameGetFrameNum() - (state.last_hop or -100) < 8 or (not is_mine(attack) and dy < -0.8)
    if not is_standing or is_hopping then
        state.air_frames = (state.air_frames or 0) + 1
        state.ground_frames = 0
        state.density = math.max(0, (state.density or 0) - 0.2)
        return state.air_frames > 2 and "coil5" or "coil4"
    end
    state.air_frames = 0
    local controls = EntityGetFirstComponentIncludingDisabled(attack.shooter, "ControlsComponent")
    local is_calm = controls ~= nil and ComponentGetValue2(controls, "mButtonDownDown")
    local is_moving = math.abs(rider.vx) > 0.3 and not is_calm
    if is_moving ~= state.was_moving then
        state.was_moving = is_moving
        state.ground_frames = 0
    end
    state.ground_frames = state.ground_frames + 1
    if is_moving then
        state.density = math.min(1, state.ground_frames / COIL_FRAMES)
        if state.ground_frames >= HOP_FRAMES then
            state.ground_frames = 0
            state.last_hop = GameGetFrameNum()
            move_rider(attack, nil, -HOP_SPEED * rider.weapon.jump)
        end
    elseif state.ground_frames <= COIL_FRAMES then
        -- It has just landed.
        state.density = state.ground_frames / COIL_FRAMES
    else
        state.density = 0.5 + 0.5 * math.cos(TWO_PI * (state.ground_frames - COIL_FRAMES) / IDLE_COIL_FRAMES)
    end
    return "coil" .. math.floor((1 - state.density) * 4 + 0.5)
end

function types.spring(attack)
    local weapon, player, frame = attack.weapon, attack.shooter, attack.frame
    local state = get_state(player, attack.wand)
    local x, y = EntityGetTransform(player)
    local power = read_power(attack, state.density or 0)
    if frame == 1 then
        local aim = tools.get_aim(player)
        if is_on_ground(x, y) and math.sin(aim) > -math.sin(SPRING_ANGLE) then
            aim = math.atan2(-math.sin(SPRING_ANGLE), math.cos(SPRING_ANGLE) * get_turn(aim))
        end
        local speed = math.sqrt(2 * SPRING_GRAVITY * weapon.reach * (OPEN_HEIGHT + (1 - OPEN_HEIGHT) * power))
        attack.angle = aim
        attack.vx, attack.vy = math.cos(aim) * speed, math.sin(aim) * speed
        stamina.use(player, weapon.stamina * (0.5 + 0.5 * power))
        EntityLoad(dir .. "dust.xml", x, y + FEET_Y)
    end
    local turn = get_turn(attack.angle)
    local is_landing = frame > 6 and attack.vy > 0 and is_on_ground(x, y)
    local is_over = is_landing or frame >= SPRING_FRAMES or not is_riding(attack)
    -- The rest of the way it falls like always.
    move_rider(attack, attack.vx * (is_over and 0.5 or 1), attack.vy)
    attack.vy = math.min(MAX_FALL_SPEED, attack.vy + SPRING_GRAVITY / 60)
    protect(attack)
    local strength = weapon.open + (1 - weapon.open) * power * power
    run_over(attack, x, y, turn, strength)
    -- The coils are longer than legs.
    run_over(attack, x, y + 7, turn, strength)
    break_blocks(attack, x, y, math.atan2(attack.vy, attack.vx))
    share_hits(attack)
    attack.x, attack.y = x + turn * HORSE_FRONT, y + HORSE_Y
    local pitch = math.atan2(-attack.vy, math.abs(attack.vx)) * 0.5
    set_ride(attack, turn, "coil5", math.max(-0.5, math.min(0.6, pitch)))
    return is_over
end

---- Ghost horse

-- They stay where they are and hurt whoever touches them, until they fade or `is_charging` is set.
local function leave_image(state, attack, x, y, turn, animation)
    state.image_hits = state.image_hits or {}
    state.images = state.images or {}
    state.last_image = { x = x, y = y }
    local weapon = setmetatable({ knockback = attack.weapon.knockback * 0.4 }, { __index = attack.weapon })
    local part = make_part(attack, attack.weapon.image, {
        weapon = weapon,
        -- Several of them at the same place aren't worse than one.
        hits = state.image_hits,
        again = IMAGE_AGAIN,
        angle = turn > 0 and 0 or math.pi,
    })
    local image = { number = 0 }
    local charging, charge_frame = nil, 0
    part.pictures.image = create_horse("ghost", animation, x, y + FEET_Y, turn, 0.5)
    add_effect(part, function(effect)
        if not image.is_charging then
            if effect.frame % 3 == 1 then
                run_over(part, x, y, turn, part.power)
            end
            set_alpha(part.pictures.image, 0.5 * (1 - effect.frame / IMAGE_FRAMES) + 0.08)
            image.is_over = image.is_over or effect.frame >= IMAGE_FRAMES
            return image.is_over
        end
        charge_frame = charge_frame + 1
        if charge_frame <= image.number * HAUNT_DELAY then
            return false
        end
        if charging == nil then
            charging = make_part(attack, attack.weapon.haunt, { angle = part.angle })
            image.last_frame = charge_frame + HAUNT_FRAMES
        end
        if not RaytracePlatforms(x, y - 4, x + turn * (HAUNT_SPEED + 6), y - 4) then
            x = x + turn * HAUNT_SPEED
        end
        run_over(charging, x, y, turn, charging.power)
        EntitySetTransform(part.pictures.image, x, y + FEET_Y, 0, turn, 1)
        set_alpha(part.pictures.image, 0.9 * (image.last_frame - charge_frame + 2) / (HAUNT_FRAMES + 2))
        return charge_frame >= image.last_frame
    end)
    table.insert(state.images, image)
    for i = #state.images, 1, -1 do
        if state.images[i].is_over then
            table.remove(state.images, i)
        end
    end
    if #state.images > MAX_IMAGES then
        table.remove(state.images, 1).is_over = true
    end
end

local function is_far_from_last_image(state, x, y, distance)
    local last = state.last_image
    return last == nil or (last.x - x) ^ 2 + (last.y - y) ^ 2 >= distance * distance
end

function habits.haunt(state, attack, rider, dx, dy, is_standing)
    local x, y = EntityGetTransform(attack.shooter)
    if dx * dx + dy * dy < MOVING_SPEED * MOVING_SPEED * 0.25 or math.abs(rider.vx) + math.abs(dy) < MOVING_SPEED then
        return
    end
    if is_far_from_last_image(state, x, y, IMAGE_DISTANCE) then
        leave_image(state, attack, x, y, rider.turn, is_standing and "run" or "jump")
    end
end

function types.haunt(attack)
    local weapon = attack.weapon
    local state = get_state(attack.shooter, attack.wand)
    local x, y = EntityGetTransform(attack.shooter)
    local is_over = charge(attack, get_frames(weapon.reach, weapon.charge_speed), weapon.contact)
    local turn = get_turn(attack.angle)
    if is_far_from_last_image(state, x, y, DASH_IMAGE_DISTANCE) then
        leave_image(state, attack, x, y, turn, "charge")
    end
    set_ride(attack, turn, "charge", 0, 0.55)
    if is_over then
        for number, image in ipairs(state.images or {}) do
            image.is_charging, image.number = true, number - 1
        end
        state.images = {}
        play_sound("bullet_fire_heavy", x, y)
    end
    return is_over
end

---- Used by other files

-- `rider` has their improved `weapon`, its `element` and the `bonus` of its spells.
local function read_rider(attack, rider)
    attack.weapon, attack.element, attack.bonus = rider.weapon, rider.element, rider.bonus
    attack.angle = rider.turn > 0 and 0 or math.pi
    tools.read_bonus(attack)
end

-- Has to be called on every frame while a horse runs without attacking.
function horse_attacks.trample(player, wand, rider, turn)
    local attack = get_trampler(player, wand)
    read_rider(attack, rider)
    local x, y = EntityGetTransform(player)
    run_over(attack, x, y, turn, rider.weapon.trample)
end

-- Has to be called on every frame for everyone who rides, also during attacks. `dx` and `dy` are how far they have
-- moved. Returns the name of the animation if this breed doesn't use the same ones as the others.
function horse_attacks.move(player, wand, rider, dx, dy, is_standing)
    local state = get_state(player, wand)
    state.frame = GameGetFrameNum()
    local habit = habits[rider.weapon.attack]
    if habit == nil then
        return
    end
    state.attack = state.attack or { shooter = player, wand = wand, hits = {}, holes = {}, pictures = {} }
    read_rider(state.attack, rider)
    return habit(state, state.attack, rider, dx, dy, is_standing)
end

function horse_attacks.update()
    update_effects()
    local frame = GameGetFrameNum()
    for player, state in pairs(states) do
        -- They don't ride anymore.
        if frame - state.frame > 2 then
            for _, foal in ipairs(state.foals or {}) do
                EntityLoad(dir .. "dust.xml", foal.x, foal.y)
                EntityKill(foal.picture)
            end
            states[player] = nil
        end
    end
    if frame % 60 == 23 then
        for player, _ in pairs(tramplers) do
            if not EntityGetIsAlive(player) then
                tramplers[player] = nil
                powers[player] = nil
            end
        end
    end
end

function horse_attacks.set_tools(new_tools)
    tools = new_tools
end

return horse_attacks
