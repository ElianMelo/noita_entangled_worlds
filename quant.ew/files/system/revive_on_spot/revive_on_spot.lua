-- "Revive where you died" mode: a dead player leaves a heart at the place of death, and it always stays there. The user
-- asked for that, hearts that moved to teammates got stuck in places. There are two ways to come back:
-- - at the heart, once a living teammate has stood next to it for long enough.
-- - at the last safe point, by pressing a button. That's possible after some time, and works from everywhere. The safe
--   point is the last holy mountain this player has been in, or the start of the world.
--
-- Both only work while somebody else is alive and still in the game. The run ends when everyone is dead.
--
-- The dead player's own game decides when the revive happens, everyone else only gets told the progress.

local tether = dofile_once("mods/quant.ew/files/system/player_tether/player_tether.lua")
local spectate = dofile_once("mods/quant.ew/files/system/spectate/spectate.lua")

local rpc = net.new_rpc_namespace()

local module = {}

module.marker_path = "mods/quant.ew/files/system/revive_on_spot/revive_marker.xml"

-- How close a teammate has to be to the marker, in pixels.
local REVIVE_RADIUS = 28
-- Players often die mid-air, the marker drops down to the ground if it's at most this far below.
local MAX_DROP = 256
-- Distance between the center of the marker and the ground.
local MARKER_HEIGHT = 6
-- Progress is lost slower than it's gained, so being knocked away for a moment doesn't start it over.
local DECAY_PER_FRAME = 0.5
local PROGRESS_SEND_INTERVAL = 6
-- Dead players see their own heart for this long before the camera moves to a teammate, in frames.
local SPECTATE_DELAY = 120
local DEFAULT_SELF_REVIVE_TIME = 30
local DEFAULT_KEY = 21 -- R
local GAMEPAD_BUTTON = 23 -- A
-- Saved with the world, there is one for every new game plus.
local SAFE_POINT = "ew_safe_point_"
local SAFE_POINT_INTERVAL = 15
-- Players who come back far away are held in place until the world around them is there, but not longer than this many
-- frames.
local MIN_LOADING = 5
local MAX_LOADING = 1200
local LOADED_RADIUS = 40
-- How far away from the place of the revive a free one is looked for.
local MAX_SPACE_DISTANCE = 48
local SPACE_STEP = 8

local gui = GuiCreate()

local progress_frames = 0
local last_sent_progress = 0
-- nil if this player isn't dead.
local death_frame
local wants_self_revive = false

local function frames_to_revive()
    return math.max(1, (ctx.proxy_opt.revive_time or 3) * 60)
end

function module.find_marker_pos(x, y)
    local did_hit, _, hit_y = RaytraceSurfacesAndLiquiform(x, y, x, y + MAX_DROP)
    if did_hit then
        return x, hit_y - MARKER_HEIGHT
    end
    return x, y
end

-- Players come back with the starting health picked in the lobby, but never with more than their max hp.
function module.get_revived_hp(max_hp)
    local health = (ctx.proxy_opt.starting_health or 100) + (ctx.proxy_opt.roguelite_max_health or 0)
    return math.min(max_hp, health / 25)
end

local function can_revive(peer_id, player_data)
    return peer_id ~= ctx.my_id
        and not player_data.dc
        and EntityGetIsAlive(player_data.entity)
        and not EntityHasTag(player_data.entity, "ew_notplayer")
        and (player_data.status == nil or player_data.status.is_alive)
end

-- Returns peer id and distance of the closest living teammate.
local function find_closest_teammate(x, y)
    local closest, closest_distance = nil, math.huge
    for peer_id, player_data in pairs(ctx.players) do
        if can_revive(peer_id, player_data) then
            local px, py = EntityGetTransform(player_data.entity)
            if px ~= nil then
                local distance = math.sqrt((px - x) ^ 2 + (py - y) ^ 2)
                if distance < closest_distance then
                    closest, closest_distance = peer_id, distance
                end
            end
        end
    end
    return closest, closest_distance
end

local function is_teammate_near(x, y)
    local _, distance = find_closest_teammate(x, y)
    return distance <= REVIVE_RADIUS
end

function rpc.set_progress(progress)
    ctx.rpc_player_data.revive_progress = progress
end

local function share_progress(progress)
    ctx.my_player.revive_progress = progress
    if progress ~= last_sent_progress and GameGetFrameNum() % PROGRESS_SEND_INTERVAL == 0 then
        last_sent_progress = progress
        rpc.set_progress(progress)
    end
end

-- Has to be called every frame while the local player is dead. Returns true once they should be revived.
function module.update_dead_player()
    local x, y = EntityGetTransform(ctx.my_player.entity)
    if x == nil then
        return false
    end
    if is_teammate_near(x, y) then
        progress_frames = progress_frames + 1
    else
        progress_frames = math.max(0, progress_frames - DECAY_PER_FRAME)
    end
    share_progress(math.min(1, progress_frames / frames_to_revive()))
    return progress_frames >= frames_to_revive()
end

---- The safe point

local function safe_point_key()
    return SAFE_POINT .. SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")
end

local function read_safe_point()
    local place, x, y = string.match(GlobalsGetValue(safe_point_key(), ""), "^(.-);(-?%d+);(-?%d+)$")
    return place, tonumber(x), tonumber(y)
end

-- It's where the player first stood in a holy mountain. That's the side with the portal, the other one collapses when
-- somebody leaves.
local function update_safe_point()
    if GameGetFrameNum() % SAFE_POINT_INTERVAL ~= 0 or not player_fns.is_my_player_in_control() then
        return
    end
    local x, y = EntityGetTransform(ctx.my_player.entity)
    local place = x and tether.get_holy_mountain(x, y)
    if place == nil or place == read_safe_point() then
        return
    end
    local character_data = EntityGetFirstComponentIncludingDisabled(ctx.my_player.entity, "CharacterDataComponent")
    if character_data ~= nil and ComponentGetValue2(character_data, "is_on_ground") then
        GlobalsSetValue(safe_point_key(), place .. ";" .. math.floor(x) .. ";" .. math.floor(y))
    end
end

-- Returns the position, and what it's called.
function module.get_safe_point()
    local place, x, y = read_safe_point()
    if place ~= nil then
        return x, y, "the last Holy Mountain"
    end
    -- ctx.initial_player_pos is where the save was loaded, that can be anywhere.
    return tonumber(MagicNumbersGetValue("DESIGN_PLAYER_START_POS_X")) or 227,
        tonumber(MagicNumbersGetValue("DESIGN_PLAYER_START_POS_Y")) or -85,
        "the start"
end

-- In seconds, 0 if the player can come back by themselves now.
local function get_time_left()
    local frames = (ctx.proxy_opt.self_revive_time or DEFAULT_SELF_REVIVE_TIME) * 60
    return math.max(0, math.ceil((frames - (GameGetFrameNum() - (death_frame or 0))) / 60))
end

-- Everyone who is alive is pulled into the arena, so coming back by themselves would make players immortal there.
-- Winning the fight revives them.
local function is_boss_fight()
    return ctx.cap.boss_arenas ~= nil and ctx.cap.boss_arenas.is_fighting()
end

local function can_self_revive()
    return get_time_left() == 0 and not is_boss_fight() and ctx.cap.health.is_anyone_alive()
end

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_self_revive") or DEFAULT_KEY) or DEFAULT_KEY
end

local function is_button_pressed()
    if ctx.is_texting then
        return false
    end
    return InputIsKeyJustDown(get_key())
        or (not ModSettingGet("quant.ew.no_gamepad") and InputIsJoystickButtonJustDown(0, GAMEPAD_BUTTON))
end

-- Has to be called every frame while the local player is dead. Returns true once they come back at the safe point.
function module.update_self_revive()
    if death_frame == nil then
        -- The game was closed while they were dead.
        death_frame = GameGetFrameNum()
    end
    local is_wanted = (wants_self_revive or is_button_pressed()) and can_self_revive()
    wants_self_revive = false
    return is_wanted
end

---- Coming back

local function is_solid(x, y)
    return (RaytracePlatforms(x, y, x + 1, y))
end

local function is_free(x, y)
    for dx = -3, 3, 3 do
        for dy = -10, 3 do
            if is_solid(x + dx, y + dy) then
                return false
            end
        end
    end
    return true
end

-- Returns the closest place where a player fits, or nil if there isn't any.
local function find_space(x, y)
    for distance = 0, MAX_SPACE_DISTANCE, SPACE_STEP do
        for dy = -distance, distance, SPACE_STEP do
            for dx = -distance, distance, SPACE_STEP do
                if math.max(math.abs(dx), math.abs(dy)) == distance and is_free(x + dx, y + dy) then
                    return x + dx, y + dy
                end
            end
        end
    end
end

local function put_player(entity, x, y)
    EntitySetTransform(entity, x, y)
    local character_data = EntityGetFirstComponentIncludingDisabled(entity, "CharacterDataComponent")
    if character_data ~= nil then
        ComponentSetValue2(character_data, "mVelocity", 0, 0)
    end
end

local function is_loaded(x, y)
    local left, top = math.floor(x - LOADED_RADIUS), math.floor(y - LOADED_RADIUS)
    return DoesWorldExistAt(left, top, left + 2 * LOADED_RADIUS, top + 2 * LOADED_RADIUS)
end

-- Has to be called right after a revive. Dead players can watch somebody far away, so the world around them might not
-- be there yet, which would let them fall through it. `on_ready` is called once they can move.
function module.settle(x, y, on_ready)
    local entity = ctx.my_player.entity
    async(function()
        for frame = 1, MAX_LOADING do
            if ctx.my_player.entity ~= entity or not EntityGetIsAlive(entity) then
                return
            end
            if frame > MIN_LOADING and is_loaded(x, y) then
                break
            end
            put_player(entity, x, y)
            wait(1)
        end
        local free_x, free_y = find_space(x, y)
        if free_x == nil then
            -- Being stuck inside of a wall is worse than a small hole, even in a holy mountain.
            free_x, free_y = x, y
            rpc.clear_revive_spot(math.floor(x), math.floor(y))
        end
        put_player(entity, free_x, free_y)
        on_ready()
    end)
end

---- Watching teammates

-- Has to be called every frame while the local player is dead.
-- Moves the camera to the closest living teammate, unless the player has picked who to watch.
function module.update_spectating()
    if
        ModSettingGet("quant.ew.auto_spectate") == false
        or spectate.was_picked
        or GameGetFrameNum() - (death_frame or 0) < SPECTATE_DELAY
    then
        return
    end
    local watched = ctx.players[ctx.spectating_over_peer_id]
    if watched ~= nil and can_revive(ctx.spectating_over_peer_id, watched) then
        return
    end
    local x, y = EntityGetTransform(ctx.my_player.entity)
    if x == nil then
        return
    end
    local closest = find_closest_teammate(x, y)
    if closest ~= nil then
        spectate.watch(closest)
    end
end

function module.on_death()
    death_frame = GameGetFrameNum()
    wants_self_revive = false
    spectate.was_picked = false
    module.reset_progress()
end

function module.on_revive()
    death_frame = nil
    module.reset_progress()
end

-- So that nothing carries over to the next death.
function module.reset_progress()
    progress_frames = 0
    last_sent_progress = 0
    ctx.my_player.revive_progress = 0
    rpc.reset_progress()
end

rpc.opts_reliable()
function rpc.reset_progress()
    ctx.rpc_player_data.revive_progress = 0
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.clear_revive_spot(x, y)
    -- Terrain could have fallen on top of the marker, make some space for the player.
    LoadPixelScene("mods/quant.ew/files/system/local_health/revive.png", "", x - 6, y - 13, "", true, true)
end

function module.clear_revive_spot(x, y)
    -- Holy mountains shouldn't be damaged, and there is enough space already.
    if tether.get_holy_mountain(x, y) ~= nil then
        return
    end
    rpc.clear_revive_spot(math.floor(x), math.floor(y))
end

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw_marker_label(player_data)
    local x, y = EntityGetTransform(player_data.entity)
    if x == nil then
        return
    end
    local text = player_data.name or ""
    local progress = player_data.revive_progress or 0
    if progress > 0 then
        text = text .. " - reviving " .. math.floor(progress * 100) .. "%"
    end
    local gui_x, gui_y = world2gui(x, y - 18)
    local text_w, text_h = GuiGetTextDimensions(gui, text)
    GuiText(gui, gui_x - text_w / 2, gui_y - text_h, text)
end

local function draw_hint()
    local seconds = ctx.proxy_opt.revive_time or 3
    local lines = { "You died. A teammate can revive you by standing next to your heart for " .. seconds .. "s" }
    local keys = "',' and '.' to switch players, '/' for your heart"
    if GameGetIsGamepadConnected() then
        keys = "d-pad left and right to switch players"
    end
    local watched = ctx.players[ctx.spectating_over_peer_id]
    if watched ~= nil and watched ~= ctx.my_player then
        table.insert(lines, "Watching " .. (watched.name or "a teammate") .. ". Use " .. keys)
    else
        table.insert(lines, "Watching your heart. Use " .. keys)
    end
    local w, h = GuiGetScreenDimensions(gui)
    for i, line in ipairs(lines) do
        local text_w, text_h = GuiGetTextDimensions(gui, line)
        GuiText(gui, w - 2 - text_w, h - i * (text_h + 1), line)
    end
end

local function draw_self_revive()
    local _, _, place = module.get_safe_point()
    local text
    if not ctx.cap.health.is_anyone_alive() then
        text = "Nobody is alive, so nobody can come back"
    elseif is_boss_fight() then
        text = "You come back when the boss is beaten, or when a teammate gets to your heart"
    elseif can_self_revive() then
        local button = get_key() == DEFAULT_KEY and "R" or "your revive button"
        if GameGetIsGamepadConnected() then
            button = "A"
        end
        text = "[Press " .. button .. " to come back at " .. place .. "]"
    else
        text = "You can come back at " .. place .. " in " .. get_time_left() .. "s"
    end
    local w, h = GuiGetScreenDimensions(gui)
    local x, y = (w - GuiGetTextDimensions(gui, text)) / 2, h * 0.78
    if not can_self_revive() then
        GuiText(gui, x, y, text)
    elseif GuiButton(gui, 1, x, y, text) then
        wants_self_revive = true
    end
end

function module.on_world_update()
    update_safe_point()
    GuiStartFrame(gui)
    GuiZSet(gui, 11)
    if GameHasFlagRun("ending_game_completed") then
        return
    end
    for _, player_data in pairs(ctx.players) do
        if EntityGetIsAlive(player_data.entity) and EntityHasTag(player_data.entity, "ew_notplayer") then
            draw_marker_label(player_data)
        end
    end
    if GameHasFlagRun("ew_flag_notplayer_active") then
        draw_hint()
        draw_self_revive()
    end
end

return module
