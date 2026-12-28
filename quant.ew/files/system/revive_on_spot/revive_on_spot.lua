-- "Revive where you died" mode: a dead player leaves a marker at the place of death,
-- and is revived there once a living teammate has stood next to it for long enough.
-- There are also two optional ways to revive someone who is too far away, both use holy mountains:
-- - revive_at_checkpoint: dead players come back as soon as a living teammate enters the portal to one.
-- - revive_in_safe_room: the marker moves to a living teammate who is in one.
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
-- Portals move players right away, this only makes sure that they have really arrived, in frames.
local PORTAL_DELAY = 10
-- Players who were just revived can appear in a holy mountain too, but they didn't enter a portal.
local JUST_REVIVED_FRAMES = 60
-- How long a teammate has to be in a holy mountain before the marker moves there, in frames.
local SAFE_ROOM_DELAY = 60
-- The marker doesn't move away from teammates who are at most this far, as they could be on their way to it.
local KEEP_MARKER_RADIUS = 600
-- Dead players see their own heart for this long before the camera moves to a teammate, in frames.
local SPECTATE_DELAY = 120

local gui = GuiCreate()

local progress_frames = 0
local last_sent_progress = 0
local death_frame = 0
-- peer id -> { id = holy mountain the player is in, since = frame, used_portal = did they get there by themselves }
local in_holy_mountain = {}
-- peer id -> frame
local last_seen_dead = {}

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

local function is_teammate_near(x, y)
    for peer_id, player_data in pairs(ctx.players) do
        if can_revive(peer_id, player_data) then
            local px, py = EntityGetTransform(player_data.entity)
            if px ~= nil then
                local dx, dy = px - x, py - y
                if dx * dx + dy * dy <= REVIVE_RADIUS * REVIVE_RADIUS then
                    return true
                end
            end
        end
    end
    return false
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

-- Every holy mountain revives a player only once, so that waiting in one doesn't make the others immortal.
local function checkpoint_used_key(holy_mountain)
    return "ew_checkpoint_used_" .. SessionNumbersGetValue("NEW_GAME_PLUS_COUNT") .. "_" .. holy_mountain
end

-- Portals are the only regular way into holy mountains, so appearing in one means that a portal was entered.
local function track_holy_mountains()
    local frame = GameGetFrameNum()
    for peer_id, player_data in pairs(ctx.players) do
        if not can_revive(peer_id, player_data) then
            last_seen_dead[peer_id] = frame
        end
        local x, y = EntityGetTransform(player_data.entity)
        if x ~= nil then
            local holy_mountain = tether.get_holy_mountain(x, y)
            local last = in_holy_mountain[peer_id]
            if holy_mountain == nil then
                in_holy_mountain[peer_id] = nil
            elseif last == nil or last.id ~= holy_mountain then
                in_holy_mountain[peer_id] = {
                    id = holy_mountain,
                    since = frame,
                    used_portal = frame - (last_seen_dead[peer_id] or -math.huge) > JUST_REVIVED_FRAMES,
                }
            end
        end
    end
end

-- Position of a living teammate who has been in a holy mountain for some time, if it passes the check.
local function find_teammate_in_holy_mountain(min_frames, check)
    for peer_id, player_data in pairs(ctx.players) do
        local place = in_holy_mountain[peer_id]
        if
            place ~= nil
            and GameGetFrameNum() - place.since >= min_frames
            and can_revive(peer_id, player_data)
            and check(place)
        then
            local x, y = EntityGetTransform(player_data.entity)
            if x ~= nil and tether.get_holy_mountain(x, y) == place.id then
                return x, y, place.id
            end
        end
    end
end

-- Has to be called every frame while the local player is dead.
-- Returns the position to revive them at once a teammate has entered a portal.
function module.update_checkpoint()
    if not ctx.proxy_opt.revive_at_checkpoint then
        return
    end
    local x, y, holy_mountain = find_teammate_in_holy_mountain(PORTAL_DELAY, function(place)
        return place.used_portal
            and place.since >= death_frame
            and GlobalsGetValue(checkpoint_used_key(place.id), "") == ""
    end)
    if x == nil then
        return
    end
    GlobalsSetValue(checkpoint_used_key(holy_mountain), "1")
    return x, y
end

-- Can a living teammate get to the marker without waiting for the next holy mountain?
local function is_marker_reachable(x, y)
    local marker_place = tether.get_holy_mountain(x, y)
    for peer_id, player_data in pairs(ctx.players) do
        if can_revive(peer_id, player_data) then
            local px, py = EntityGetTransform(player_data.entity)
            if px ~= nil then
                local place = tether.get_holy_mountain(px, py)
                local dx, dy = px - x, py - y
                -- There is no way back from a holy mountain, so being close to one from the outside doesn't help.
                if place ~= nil then
                    if place == marker_place then
                        return true
                    end
                elseif dx * dx + dy * dy <= KEEP_MARKER_RADIUS * KEEP_MARKER_RADIUS then
                    return true
                end
            end
        end
    end
    return false
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.move_marker(x, y)
    local marker = ctx.rpc_player_data.entity
    if EntityGetIsAlive(marker) and EntityHasTag(marker, "ew_notplayer") then
        EntitySetTransform(marker, x, y)
    end
end

-- Has to be called every frame while the local player is dead.
function module.update_safe_room()
    if not ctx.proxy_opt.revive_in_safe_room then
        return
    end
    local x, y = EntityGetTransform(ctx.my_player.entity)
    if x == nil or is_marker_reachable(x, y) then
        return
    end
    local new_x, new_y = find_teammate_in_holy_mountain(SAFE_ROOM_DELAY, function()
        return true
    end)
    if new_x ~= nil then
        progress_frames = 0
        rpc.move_marker(module.find_marker_pos(new_x, new_y))
    end
end

-- Has to be called every frame while the local player is dead.
-- Moves the camera to the closest living teammate, unless the player has picked who to watch.
function module.update_spectating()
    if
        ModSettingGet("quant.ew.auto_spectate") == false
        or spectate.was_picked
        or GameGetFrameNum() - death_frame < SPECTATE_DELAY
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
    local closest, closest_distance = nil, math.huge
    for peer_id, player_data in pairs(ctx.players) do
        if can_revive(peer_id, player_data) then
            local px, py = EntityGetTransform(player_data.entity)
            if px ~= nil then
                local distance = (px - x) ^ 2 + (py - y) ^ 2
                if distance < closest_distance then
                    closest, closest_distance = peer_id, distance
                end
            end
        end
    end
    if closest ~= nil then
        spectate.watch(closest)
    end
end

function module.on_death()
    death_frame = GameGetFrameNum()
    spectate.was_picked = false
    module.reset_progress()
end

-- The world around a far away checkpoint might not be there right after the revive, which lets the player fall through.
function module.prevent_falling(x, y)
    async(function()
        wait(40)
        local entity = ctx.my_player.entity
        if not EntityGetIsAlive(entity) or EntityHasTag(entity, "ew_notplayer") then
            return
        end
        local _, current_y = EntityGetTransform(entity)
        if current_y > y + 40 then
            EntitySetTransform(entity, x, y)
            local character_data = EntityGetFirstComponentIncludingDisabled(entity, "CharacterDataComponent")
            if character_data ~= nil then
                ComponentSetValue2(character_data, "mVelocity", 0, 0)
            end
        end
    end)
end

-- Called both on death and on revive, so that progress never carries over to the next death.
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
    local text = "You died. A teammate can revive you by standing next to your heart for " .. seconds .. "s"
    if ctx.proxy_opt.revive_at_checkpoint then
        text = text .. ", or by entering the next portal"
    end
    local lines = { text }
    if ctx.proxy_opt.revive_in_safe_room then
        table.insert(lines, "Your heart moves to teammates who are inside a Holy Mountain")
    end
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

function module.on_world_update()
    track_holy_mountains()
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
    end
end

return module
