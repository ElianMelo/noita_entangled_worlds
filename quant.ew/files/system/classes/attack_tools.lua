-- What attacks of horses (horse_attacks.lua) and of animal forms (form_attacks.lua) have in common: parts of an attack,
-- effects that go on without the player, and moving the player. Hits and pictures work like in melee.lua, it puts its
-- functions in here too: block, create_picture, find_targets, get_aim, get_cursor, get_length, hit, hit_around,
-- is_facing_away, is_holding, is_on_line, parry, read_bonus, strike and throw_back.

local dir = "mods/quant.ew/files/system/classes/"

local tools = {}

-- Feet are this much below the position of the player.
tools.FEET_Y = 3
local FEET_Y = tools.FEET_Y
-- Players are protected for a bit longer than the attack takes. It's renewed all the time, as some attacks take as long
-- as the player wants.
local PROTECTION_FRAMES = 5
local PROTECTION_INTERVAL = 4
local WAVE_SPEED = 5
local WAVE_HEIGHT = 14
local ROCK_DISTANCE = 9
local ROCK_FRAMES = 16

local rpc = net.new_rpc_namespace()

-- What goes on without the player: `update` is called once per frame until it returns true. `attack` has their hits.
local effects = {}
-- player -> `value` and `frame`, see `read_power`
local powers = {}

function tools.get_turn(angle)
    return math.cos(angle) >= 0 and 1 or -1
end

function tools.play_sound(name, x, y)
    GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/" .. name .. "/create", x, y)
end

function tools.limit(x, y, max)
    local length = math.sqrt(x * x + y * y)
    if length > max then
        return x / length * max, y / length * max
    end
    return x, y
end

-- How long it takes to move this far, `speed` is in pixels per second.
function tools.get_frames(distance, speed)
    return math.floor(distance * 60 / speed + 0.5)
end

---- Effects

-- Hits of a part of an attack are counted on their own, so somebody can be hit by several of them. Spells that make
-- hits stronger add as much less as the part is weaker.
function tools.make_part(attack, power, values)
    -- `touch` belongs only to the attack itself.
    local part = { hits = {}, holes = {}, pictures = {}, power = power, angle = attack.angle, touch = false }
    part.extra_damage = attack.extra_damage * math.min(1, power)
    for name, value in pairs(values or {}) do
        part[name] = value
    end
    return setmetatable(part, { __index = attack })
end

function tools.add_effect(attack, update)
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

---- Pictures

function tools.set_alpha(entity, alpha)
    for _, sprite in ipairs(EntityGetComponentIncludingDisabled(entity, "SpriteComponent") or {}) do
        ComponentSetValue2(sprite, "alpha", alpha)
    end
end

function tools.set_animation(entity, animation)
    for _, sprite in ipairs(EntityGetComponentIncludingDisabled(entity, "SpriteComponent") or {}) do
        ComponentSetValue2(sprite, "rect_animation", animation)
        ComponentSetValue2(sprite, "next_rect_animation", animation)
    end
end

-- Pictures that can be seen in the dark.
function tools.create_glow(file, middle_x, middle_y, z)
    local picture = tools.create_picture(file, middle_x, middle_y, z)
    local sprite = EntityGetFirstComponentIncludingDisabled(picture, "SpriteComponent")
    ComponentSetValue2(sprite, "emissive", true)
    EntityRefreshSprite(picture, sprite)
    return picture
end

-- Has to be called on every frame of an attack. `tilt` is how far the animal has reared up, in radians. Returns what
-- riding.lua and druid.lua get, attacks can add more to it.
function tools.set_ride(attack, turn, animation, tilt, alpha)
    -- Attacks can take longer than `delay` with some parts, the next one starts right after them then.
    tools.block(attack, 3)
    attack.ride = { turn = turn, animation = animation, tilt = tilt or 0, alpha = alpha or 1 }
    return attack.ride
end

---- Players

function tools.is_mine(attack)
    return attack.shooter == ctx.my_player.entity
end

-- Whether the player still holds the horse or the staff that attacks.
function tools.is_held(attack)
    return player_fns.get_active_held_item(attack.shooter) == attack.wand
end

-- Only the player's own game moves them, the others see where they are. Speeds that are nil stay the same.
function tools.move_player(attack, vx, vy)
    local character_data = EntityGetFirstComponentIncludingDisabled(attack.shooter, "CharacterDataComponent")
    if tools.is_mine(attack) and character_data ~= nil then
        local old_x, old_y = ComponentGetValue2(character_data, "mVelocity")
        ComponentSetValue2(character_data, "mVelocity", vx or old_x, vy or old_y)
    end
end

function tools.is_on_ground(x, y)
    return (RaytracePlatforms(x, y, x, y + FEET_Y + 4))
end

-- Has to be called on every frame of the attack during which nothing can hurt the player.
function tools.protect(attack)
    if not tools.is_mine(attack) or GameGetFrameNum() < (attack.next_protection or 0) then
        return
    end
    attack.next_protection = GameGetFrameNum() + PROTECTION_INTERVAL
    local effect = LoadGameEffectEntityTo(attack.shooter, dir .. "dash_protection.xml")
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
function tools.read_power(attack, estimate)
    if attack.power == nil then
        attack.power = estimate
        if tools.is_mine(attack) then
            rpc.set_power(estimate)
        end
    end
    local power = powers[attack.shooter]
    if power ~= nil and not tools.is_mine(attack) then
        powers[attack.shooter] = nil
        if GameGetFrameNum() - power.frame < 30 then
            attack.power = power.value
        end
    end
    return attack.power
end

-- Returns what this player holds, or nil if they can't do anything with it.
function tools.get_held(player_data)
    local player = player_data.entity
    if player == nil or player_data.dc or not EntityGetIsAlive(player) or EntityHasTag(player, "ew_notplayer") then
        return
    end
    if player_data.status ~= nil and not player_data.status.is_alive then
        return
    end
    local wand = player_fns.get_active_held_item(player)
    if wand ~= nil and wand ~= 0 and EntityGetIsAlive(wand) then
        return wand
    end
end

---- Hits

-- Everyone in front of this position and behind it is hit. `turn` is 1 if it goes to the right and -1 if it goes to the
-- left.
function tools.run_over(attack, x, y, turn, power, front, back)
    local targets = tools.find_targets(attack, x, y, front)
    tools.strike(attack, targets, x, y, x + turn * front, y, power, attack.angle)
    tools.strike(attack, targets, x, y, x - turn * back, y, power, attack.angle)
end

-- Two holes above each other, so that the player fits through. `length` is how far away they can be.
function tools.break_blocks(attack, x, y, angle, length)
    -- Holes that are too close to each other count as the same one.
    local distance = math.max(7, attack.weapon.dig + 1)
    for _, height in ipairs({ -distance, 0 }) do
        tools.get_length(attack, x, y + height, angle, length)
    end
end

-- Follows the ground. Returns nil if something is in the way, and otherwise the new position and speed of falling.
function tools.walk(x, y, turn, speed, fall)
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

local function raise_rock(attack, x, ground, height)
    local part = tools.make_part(attack, 0)
    part.pictures.rock = tools.create_picture(dir .. "horses/rock.png", 5, 12, -1.2)
    EntityLoad(dir .. "horses/dust.xml", x, ground)
    tools.add_effect(part, function(effect)
        local size = math.sin(math.min(1, effect.frame / ROCK_FRAMES) * math.pi)
        EntitySetTransform(part.pictures.rock, x, ground + 1, 0, 1, math.max(0.05, size * height))
        return effect.frame >= ROCK_FRAMES
    end)
end

-- Rocks that come out of the ground one after another. They only hit who stands on it, and end where it does. `wave`
-- and `wave_distance` of the weapon are how strong it is and how far it gets, compared to the attack itself.
function tools.send_ground_wave(attack, x, y, turn, power)
    local values = { angle = -math.pi / 2 + turn * math.rad(25) }
    local part = tools.make_part(attack, power * attack.weapon.wave, values)
    local left, until_rock = attack.weapon.reach * attack.weapon.wave_distance * power, ROCK_DISTANCE
    tools.add_effect(part, function()
        local new_x, new_y, fall = tools.walk(x, y, turn, WAVE_SPEED, 0)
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

function tools.update()
    update_effects()
    if GameGetFrameNum() % 60 == 23 then
        for player, _ in pairs(powers) do
            if not EntityGetIsAlive(player) then
                powers[player] = nil
            end
        end
    end
end

return tools
