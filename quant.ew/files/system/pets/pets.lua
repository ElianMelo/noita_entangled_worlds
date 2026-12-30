-- Every player has a horse that follows them. It walks and runs, and grows wings when it can't get to its player on the
-- ground. Every game moves all of the horses by itself, nothing is sent about where they are. Players can hide theirs
-- with a key, and only that is told to the others.

local dir = "mods/quant.ew/files/system/pets/"

local rpc = net.new_rpc_namespace()

local module = {}

local TAG = "ew_pet"
local DEFAULT_KEY = 19 -- P
local IS_HIDDEN = "quant.ew.pet_hidden"

-- Same as in scripts/make_pet_art.py.
local COATS = { "brown", "black", "white", "golden", "grey", "chestnut" }

-- In pixels. It stands this far behind its player, and starts to walk when it's too far away from there.
local DISTANCE = 24
local PATIENCE = 14
-- Nobody sees horses that are further away than this.
local VISIBLE_DISTANCE = 700
-- It appears next to its player instead of flying this far.
local MAX_DISTANCE = 330
-- How high steps can be, and how far below it the ground can be so that it lands.
local STEP_HEIGHT = 9
local LANDING_HEIGHT = 16
-- It flies if there is no way to its player for this many frames.
local STUCK_FRAMES = 25
local MAX_HEIGHT_DIFFERENCE = 42
local GRAVITY = 0.25

-- peer id -> `entity`, `x`, `y`, `vy`, `turn`, `is_flying`, `stuck` frames, `animation`
local pets = {}
-- peer id -> true
local hidden = {}
local were_leftovers_removed = false
local was_hint_shown = false

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_pet") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_key_name()
    return get_key() == DEFAULT_KEY and "P" or "your pet button"
end

rpc.opts_reliable()
function rpc.set_hidden(is_hidden)
    hidden[ctx.rpc_peer_id] = is_hidden or nil
end

local function set_hidden(is_hidden)
    hidden[ctx.my_id] = is_hidden or nil
    rpc.set_hidden(is_hidden)
end

function module.on_should_send_updates()
    rpc.set_hidden(hidden[ctx.my_id] == true)
end

-- Always the same for a player, and everyone sees the same one.
local function get_coat(peer_id)
    local sum = 0
    for i = 1, #peer_id do
        sum = sum + string.byte(peer_id, i) * i
    end
    return COATS[sum % #COATS + 1]
end

local function remove(peer_id)
    local pet = pets[peer_id]
    if pet ~= nil and EntityGetIsAlive(pet.entity) then
        EntityKill(pet.entity)
    end
    pets[peer_id] = nil
end

local function set_animation(pet, name)
    if pet.animation == name then
        return
    end
    pet.animation = name
    local sprite = EntityGetFirstComponentIncludingDisabled(pet.entity, "SpriteComponent")
    ComponentSetValue2(sprite, "rect_animation", name)
    ComponentSetValue2(sprite, "next_rect_animation", name)
end

local function create(peer_id, x, y, turn)
    local pet = { x = x, y = y, vy = 0, turn = turn, is_flying = false, stuck = 0, animation = "stand" }
    pet.entity = EntityLoad(dir .. "horse.xml", x, y)
    local sprite = EntityGetFirstComponentIncludingDisabled(pet.entity, "SpriteComponent")
    ComponentSetValue2(sprite, "image_file", dir .. "horse_" .. get_coat(peer_id) .. ".xml")
    EntityRefreshSprite(pet.entity, sprite)
    pets[peer_id] = pet
    return pet
end

local function is_solid(x, y)
    return (RaytracePlatforms(x, y, x + 1, y))
end

-- Returns the height of the ground, `up` pixels above to `down` pixels below this position.
local function find_ground(x, y, up, down)
    if is_solid(x, y - up) then
        return
    end
    local did_hit, _, hit_y = RaytracePlatforms(x, y - up, x, y + down)
    if did_hit then
        return hit_y
    end
end

-- Returns if it could move. `speed` is negative to the left.
local function walk(pet, speed)
    local direction = speed > 0 and 1 or -1
    -- In front of its chest.
    if RaytracePlatforms(pet.x, pet.y - STEP_HEIGHT - 1, pet.x + speed + direction * 7, pet.y - STEP_HEIGHT - 1) then
        return false
    end
    pet.x = pet.x + speed
    return true
end

local function update_on_ground(pet, target_x, player_y)
    local dx = target_x - pet.x
    local is_far = math.abs(dx) > (pet.is_walking and 3 or PATIENCE)
    pet.is_walking = is_far
    local is_stuck = math.abs(pet.y - player_y) > MAX_HEIGHT_DIFFERENCE
    local animation = "stand"
    if is_far then
        local speed = math.max(0.7, math.min(4.5, math.abs(dx) * 0.045))
        pet.turn = dx > 0 and 1 or -1
        if walk(pet, math.min(speed, math.abs(dx)) * pet.turn) then
            animation = speed > 1.5 and "run" or "walk"
        else
            is_stuck = true
        end
    end

    local ground = pet.vy >= 0 and find_ground(pet.x, pet.y, STEP_HEIGHT, 3 + pet.vy)
    if ground then
        pet.y = ground
        pet.vy = 0
    else
        pet.vy = math.min(6, pet.vy + GRAVITY)
        pet.y = pet.y + pet.vy
    end
    set_animation(pet, animation)

    pet.stuck = is_stuck and pet.stuck + 1 or 0
    if pet.stuck > STUCK_FRAMES then
        pet.is_flying = true
    end
end

-- Nothing stops it in the air.
local function update_in_air(pet, target_x, player_y)
    local target_y = player_y - 4
    local dx, dy = target_x - pet.x, target_y - pet.y
    local distance = math.sqrt(dx * dx + dy * dy)
    if distance > 2 then
        local speed = math.min(distance, math.max(0.8, math.min(7, distance * 0.07)))
        pet.x = pet.x + dx / distance * speed
        pet.y = pet.y + dy / distance * speed
    end
    if math.abs(dx) > 4 then
        pet.turn = dx > 0 and 1 or -1
    end
    set_animation(pet, "fly")

    local ground = distance < 30 and find_ground(pet.x, pet.y, 0, LANDING_HEIGHT)
    if ground and not is_solid(pet.x, pet.y - STEP_HEIGHT) then
        pet.is_flying = false
        pet.is_walking = false
        pet.stuck = 0
        pet.vy = 0
    end
end

local function is_visible(player_data)
    local entity = player_data.entity
    if player_data.dc or entity == nil or not EntityGetIsAlive(entity) or EntityHasTag(entity, "ew_notplayer") then
        return false
    end
    if player_data.status ~= nil and not player_data.status.is_alive then
        return false
    end
    local x, y = EntityGetTransform(entity)
    local camera_x, camera_y = GameGetCameraPos()
    return math.abs(x - camera_x) < VISIBLE_DISTANCE and math.abs(y - camera_y) < VISIBLE_DISTANCE
end

local function update_pet(peer_id, player_data)
    -- Set by classes/riding.lua, horse tamers don't need another one while they ride.
    local is_riding = ctx.is_riding ~= nil and ctx.is_riding(peer_id)
    if hidden[peer_id] or is_riding or not is_visible(player_data) then
        remove(peer_id)
        return
    end
    local player_x, player_y, _, scale_x = EntityGetTransform(player_data.entity)
    local turn = scale_x >= 0 and 1 or -1
    -- Players can look around while they stand, the horse doesn't run to the other side for that.
    local pet = pets[peer_id]
    local side = pet ~= nil and (pet.x < player_x and -1 or 1) or -turn
    local target_x = player_x + side * DISTANCE

    if pet == nil or not EntityGetIsAlive(pet.entity) then
        pet = create(peer_id, target_x, player_y, turn)
        pet.is_flying = true
    elseif (pet.x - player_x) ^ 2 + (pet.y - player_y) ^ 2 > MAX_DISTANCE * MAX_DISTANCE then
        pet.x, pet.y = target_x, player_y
        pet.is_flying = true
    end
    if pet.is_flying then
        update_in_air(pet, target_x, player_y)
    else
        update_on_ground(pet, target_x, player_y)
    end
    EntitySetTransform(pet.entity, pet.x, pet.y, 0, pet.turn, 1)
end

local function update_key()
    if not was_hint_shown and player_fns.is_my_player_in_control() then
        was_hint_shown = true
        local is_hidden = hidden[ctx.my_id]
        GamePrint("Press " .. get_key_name() .. (is_hidden and " to call your horse" or " to hide your horse"))
    end
    if ctx.is_texting or ctx.is_inventory_open or not InputIsKeyJustDown(get_key()) then
        return
    end
    local is_hidden = not hidden[ctx.my_id]
    set_hidden(is_hidden)
    -- Also for the next run.
    ModSettingSet(IS_HIDDEN, is_hidden)
    GamePrint(is_hidden and "Your horse is gone, press " .. get_key_name() .. " to call it" or "Your horse is back")
end

function module.on_local_player_spawn()
    -- The others are told by on_should_send_updates.
    hidden[ctx.my_id] = ModSettingGet(IS_HIDDEN) == true or nil
end

function module.on_world_update()
    if not were_leftovers_removed then
        -- They are saved with the world if the game is closed.
        were_leftovers_removed = true
        for _, entity in ipairs(EntityGetWithTag(TAG) or {}) do
            EntityKill(entity)
        end
    end
    update_key()
    for peer_id, player_data in pairs(ctx.players) do
        update_pet(peer_id, player_data)
    end
    for peer_id, _ in pairs(pets) do
        if ctx.players[peer_id] == nil then
            remove(peer_id)
        end
    end
end

return module
