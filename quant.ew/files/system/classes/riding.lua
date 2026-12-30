-- Riding horses. A horse is an item, whoever holds one rides it: they run faster and jump higher, and everyone they run
-- over is hurt. Attacks and what only some breeds do are in horse_attacks.lua, and hits in melee.lua.
--
-- Every game draws the horses of all players, they see what the others hold. Only the player's own game changes
-- how fast they are.

local melee = dofile_once("mods/quant.ew/files/system/classes/melee.lua")
local on_hit = dofile_once("mods/quant.ew/files/system/classes/on_hit.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local speed = dofile_once(dir .. "speed.lua")
local tools = dofile_once(dir .. "attack_tools.lua")

local riding = {}

local TAG = "ew_mount"
-- Hooves are this much below the position of the player.
local FEET_Y = 3
-- Legs are this far in front of it and behind it. Two of them stay on the ground when a standing horse tilts.
local LEGS = 7
-- The saddle is this much above the hooves. Horses that jump or fly tilt around it, so they stay under the rider.
local SADDLE_HEIGHT = 11
local STANDING = { stand = true, rear = true, strike = true, kick = true }
-- Parts of a horse can change, that's checked after this many frames.
local CHECK_INTERVAL = 20
-- In pixels per frame. Slower horses only walk, and don't hurt anyone.
local TRAMPLE_SPEED = 0.7
local RUN_SPEED = 1.1
local WALK_SPEED = 0.15
-- Shorter ones are only bumps in the ground.
local JUMP_FRAMES = 6

-- peer id -> `wand`, `horse`, what the wand has at the moment (`weapon`, `element`, `bonus`), the `mount` and how it
-- moves
local riders = {}
local were_leftovers_removed = false
-- Breeds that were explained already.
local hints = {}

local function update_speed(rider)
    local weapon = rider.weapon
    local class_speed = ctx.my_player.class == "tamer" and info.TAMER_SPEED or 1
    speed.want(weapon.speed * class_speed, weapon.jump, weapon.fly)
end

---- Pictures

local function remove(peer_id)
    local rider = riders[peer_id]
    if rider ~= nil and rider.mount ~= nil and EntityGetIsAlive(rider.mount) then
        EntityKill(rider.mount)
    end
    riders[peer_id] = nil
end

local function set_image(rider, tag, name)
    local sprite = EntityGetFirstComponentIncludingDisabled(rider.mount, "SpriteComponent", tag)
    ComponentSetValue2(sprite, "image_file", dir .. "horses/" .. name .. ".xml")
    EntityRefreshSprite(rider.mount, sprite)
end

-- `tilt` is how far it has reared up in radians, it dives if it's negative.
local function draw(rider, x, y, animation, tilt, alpha)
    if rider.mount == nil or not EntityGetIsAlive(rider.mount) then
        rider.mount = EntityLoad(dir .. "horses/mount.xml", x, y + FEET_Y)
        rider.animation, rider.image, rider.alpha = nil, nil, nil
    end
    local image = rider.horse.file .. "_" .. (rider.element and rider.element.file or "")
    if rider.image ~= image then
        rider.image = image
        set_image(rider, "horse", rider.horse.file)
        set_image(rider, "blanket", "blanket" .. (rider.element and "_" .. rider.element.file or ""))
    end
    if rider.animation ~= animation then
        rider.animation = animation
        -- Both at the same time, so the saddle moves with the horse.
        tools.set_animation(rider.mount, animation)
    end
    if rider.alpha ~= alpha then
        rider.alpha = alpha
        tools.set_alpha(rider.mount, alpha or 1)
    end
    tilt = tilt or 0
    local rotation = -tilt * rider.turn
    if STANDING[animation] then
        y = y - LEGS * math.sin(math.abs(tilt))
    else
        x = x - SADDLE_HEIGHT * math.sin(rotation)
        y = y - SADDLE_HEIGHT * (1 - math.cos(rotation))
    end
    EntitySetTransform(rider.mount, x, y + FEET_Y, rotation, rider.turn, 1)
end

---- Riders

-- Returns nil if this player doesn't ride.
local function get_rider(peer_id, player_data)
    local wand = tools.get_held(player_data)
    if wand == nil then
        remove(peer_id)
        return
    end
    local rider = riders[peer_id]
    local frame = GameGetFrameNum()
    if rider ~= nil and rider.wand == wand and frame < rider.next_check then
        return rider.horse ~= nil and rider or nil
    end
    local weapon, element = melee.inspect(wand)
    if weapon == nil or not weapon.is_horse then
        remove(peer_id)
        -- Other things don't have to be checked on every frame either.
        riders[peer_id] = { wand = wand, next_check = frame + CHECK_INTERVAL }
        return
    end
    if rider == nil or rider.horse == nil then
        local x, y, _, scale_x = EntityGetTransform(player_data.entity)
        rider = { x = x, y = y, turn = scale_x >= 0 and 1 or -1, vx = 0, air_frames = 0 }
        riders[peer_id] = rider
    end
    rider.wand, rider.horse, rider.element = wand, weapon, element
    rider.weapon = melee.get_improved(weapon, wand)
    rider.bonus = on_hit.get_bonus(on_hit.get_spells(wand), player_data.entity)
    rider.next_check = frame + CHECK_INTERVAL
    return rider
end

local function update_rider(rider, player)
    local x, y, _, scale_x = EntityGetTransform(player)
    local dx, dy = x - rider.x, y - rider.y
    rider.x, rider.y = x, y
    if math.abs(dx) > 40 then
        -- Teleported.
        dx, dy = 0, 0
    end
    -- Positions of the others don't change on every frame.
    rider.vx = rider.vx * 0.7 + dx * 0.3
    local distance = math.abs(rider.vx)
    local is_on_ground = RaytracePlatforms(x, y, x, y + FEET_Y + 5)
    rider.air_frames = is_on_ground and 0 or rider.air_frames + 1

    local habit_animation = melee.move_horse(player, rider.wand, rider, dx, dy, is_on_ground)
    local ride = melee.get_ride(player)
    if ride ~= nil then
        rider.turn = ride.turn
        draw(rider, x, y, ride.animation, ride.tilt, ride.alpha ~= 1 and ride.alpha or nil)
        return
    end
    if distance > WALK_SPEED then
        rider.turn = rider.vx > 0 and 1 or -1
    else
        rider.turn = scale_x >= 0 and 1 or -1
    end
    if distance > TRAMPLE_SPEED or (rider.air_frames > JUMP_FRAMES and dy > TRAMPLE_SPEED) then
        -- Also when it lands on somebody.
        melee.trample(player, rider.wand, rider, rider.turn)
    end
    local animation = "stand"
    if rider.air_frames > JUMP_FRAMES then
        animation = "jump"
    elseif distance > RUN_SPEED then
        animation = "run"
    elseif distance > WALK_SPEED then
        animation = "walk"
    end
    draw(rider, x, y, habit_animation or animation)
end

-- Also used by pets.lua: the horse that follows a player isn't there while they ride.
function riding.is_riding(peer_id)
    return riders[peer_id] ~= nil and riders[peer_id].horse ~= nil
end

ctx.is_riding = riding.is_riding

function riding.update()
    if not were_leftovers_removed then
        -- They are saved with the world if the game is closed.
        were_leftovers_removed = true
        for _, entity in ipairs(EntityGetWithTag(TAG) or {}) do
            EntityKill(entity)
        end
    end
    local mine
    for peer_id, player_data in pairs(ctx.players) do
        local rider = get_rider(peer_id, player_data)
        if rider ~= nil then
            melee.hide_wand(rider.wand)
            update_rider(rider, player_data.entity)
            mine = peer_id == ctx.my_id and rider or mine
        end
    end
    for peer_id, _ in pairs(riders) do
        if ctx.players[peer_id] == nil then
            remove(peer_id)
        end
    end
    if mine == nil then
        return
    end
    update_speed(mine)
    if hints[mine.horse.id] == nil then
        hints[mine.horse.id] = true
        GamePrint("You ride a " .. mine.horse.name .. ". " .. mine.horse.hint)
    end
end

return riding
