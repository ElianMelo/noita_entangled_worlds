-- Rounds of all guns, and what makes them shoot in different ways. Whoever holds the gun decides about it: shots that
-- aren't fired there aren't sent to others either.
--   Pistols, revolvers and snipers shoot once for every click.
--   Rifles shoot bursts, with a pause after each of them.
--   Shotguns load one shell after the other while nobody shoots. It always takes a moment until that starts, so they
--   are slower when they are empty.

local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local dir = "mods/quant.ew/files/system/gun_drops/"

local magazines = {
    -- Gunners reload faster.
    reload_speed = 1,
}

local DEFAULT_KEY = 21 -- R
-- Stays in the gun when it's dropped.
local ROUNDS = "ew_gun_rounds"
local BLOCK_FRAMES = 3
-- Part of the magazine that is shown as a warning.
local LOW_ROUNDS = 0.25
-- Shells are loaded after nobody has shot for this many frames.
local SHELL_WAIT = 45

local gui = GuiCreate()

-- Reload that is going on: `gun`, `start` and `finish` in frames.
local reload
local last_shot_frame = -1000
local was_hint_shown = false
-- Until the button is released.
local is_locked = false
-- How many shots of a burst were fired, and when the next one can start.
local burst_shots = 0
local burst_ready_frame = 0

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_reload") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_key_name()
    return get_key() == DEFAULT_KEY and "R" or "your reload button"
end

-- Returns nil if it isn't one of our guns. Otherwise:
--   shot: see parts.lua
--   max: how many rounds the magazine holds
--   used: rounds for every shot
--   delay: multiplier for the time between shots
local function inspect(gun)
    local core, kit = fitting.get_core(gun)
    if kit ~= parts then
        return
    end
    local shot = parts.get_shot(core.id)
    local rounds, bullets, delay = 0, 0, 0
    for _, card in ipairs(fitting.get_cards(gun)) do
        local part = parts.get_attachment(card.id) or parts.get_element(card.id)
        if part ~= nil then
            rounds = rounds + (part.effects.rounds or 0)
            bullets = bullets + (part.effects.bullets or 0)
            delay = delay + (part.effects.delay or 0)
        end
    end
    return {
        shot = shot,
        max = math.floor(shot.magazine.rounds * (1 + rounds / 100)),
        used = 1 + bullets,
        delay = parts.get_delay_multiplier(delay),
    }
end

local function get_rounds_var(gun, max)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(gun, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == ROUNDS then
            return var
        end
    end
    return EntityAddComponent2(gun, "VariableStorageComponent", { name = ROUNDS, value_int = max })
end

local function get_held_gun()
    if not player_fns.is_my_player_in_control() then
        return
    end
    local item = player_fns.get_active_held_item(ctx.my_player.entity)
    if item == nil or item == 0 or not EntityGetIsAlive(item) then
        return
    end
    local gun = inspect(item)
    if gun ~= nil then
        return item, gun
    end
end

local function play_sound(event)
    local x, y = EntityGetTransform(ctx.my_player.entity)
    GamePlaySound("data/audio/Desktop/ui.bank", event, x, y)
end

local function start_reload(item, shot)
    local frame = GameGetFrameNum()
    reload = { gun = item, start = frame, finish = frame + math.floor(shot.magazine.reload / magazines.reload_speed) }
    -- There would be a sound for every shell.
    if not shot.magazine.shells then
        play_sound("ui/item_move_over_new_slot")
    end
end

local function count_burst(gun, frame)
    local mode = gun.shot.mode
    if mode.burst == nil then
        return
    end
    local pause = math.floor(mode.pause * gun.delay + 0.5)
    -- The last burst wasn't finished, but that was long enough ago.
    if frame - last_shot_frame >= pause then
        burst_shots = 0
    end
    burst_shots = burst_shots + 1
    if burst_shots >= mode.burst then
        burst_shots = 0
        burst_ready_frame = frame + pause
    end
end

-- Called right after the local player shoots something, for every projectile of the shot.
function magazines.on_shot(projectile)
    local frame = GameGetFrameNum()
    if frame == last_shot_frame then
        return
    end
    local item, gun = get_held_gun()
    if item == nil or EntityGetFilename(projectile) ~= dir .. gun.shot.projectile .. ".xml" then
        return
    end
    count_burst(gun, frame)
    last_shot_frame = frame
    is_locked = gun.shot.mode.semi == true
    if gun.shot.magazine.shells then
        reload = nil
    end
    local var = get_rounds_var(item, gun.max)
    local rounds = math.max(0, math.min(gun.max, ComponentGetValue2(var, "value_int")) - gun.used)
    ComponentSetValue2(var, "value_int", rounds)
    if rounds == 0 then
        fitting.block_shots(item, BLOCK_FRAMES)
    end
end

local function is_button_down()
    local controls = EntityGetFirstComponentIncludingDisabled(ctx.my_player.entity, "ControlsComponent")
    return controls ~= nil and ComponentGetValue2(controls, "mButtonDownFire")
end

-- Has to be done on every frame, as the game sets when the gun can shoot again after a shot.
local function limit_shots(item)
    if is_locked and not is_button_down() then
        is_locked = false
    end
    local wait = burst_ready_frame - GameGetFrameNum()
    if wait > 0 then
        fitting.block_shots(item, math.min(BLOCK_FRAMES, wait))
    elseif is_locked then
        fitting.block_shots(item, 2)
    end
end

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw(gun, rounds)
    local text = rounds .. "/" .. gun.max
    local r, g, b = 1, 1, 1
    if gun.shot.magazine.shells and (reload ~= nil or rounds == 0) then
        text = "Loading " .. text
        r, g, b = 1, 0.85, 0.4
    elseif reload ~= nil then
        local done = (GameGetFrameNum() - reload.start) / math.max(1, reload.finish - reload.start)
        text = "Reloading " .. math.floor(done * 100) .. "%"
        r, g, b = 1, 0.85, 0.4
    elseif rounds == 0 then
        text = "Empty, press " .. get_key_name()
        r, g, b = 1, 0.4, 0.35
    elseif rounds <= gun.max * LOW_ROUNDS then
        r, g, b = 1, 0.65, 0.3
    end
    local x, y = EntityGetTransform(ctx.my_player.entity)
    local gui_x, gui_y = world2gui(x, y + 7)
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiZSetForNextWidget(gui, 11)
    GuiColorSetForNextWidget(gui, r, g, b, 0.9)
    GuiText(gui, gui_x - GuiGetTextDimensions(gui, text) / 2, gui_y, text)
end

local function should_reload(magazine, rounds)
    if magazine.shells then
        return GameGetFrameNum() - last_shot_frame >= SHELL_WAIT
    end
    if not ctx.is_texting and InputIsKeyJustDown(get_key()) then
        return true
    end
    return rounds == 0 and not magazine.manual
end

function magazines.update()
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    local item, gun = get_held_gun()
    if item == nil then
        reload = nil
        return
    end
    if reload ~= nil and reload.gun ~= item then
        reload = nil
    end

    local magazine, max = gun.shot.magazine, gun.max
    local var = get_rounds_var(item, max)
    -- There can be too many if a bigger magazine was removed.
    local rounds = math.min(max, ComponentGetValue2(var, "value_int"))
    if reload ~= nil and GameGetFrameNum() >= reload.finish then
        reload = nil
        rounds = magazine.shells and math.min(max, rounds + 1) or max
        play_sound("ui/item_equipped")
        if magazine.shells and rounds < max then
            start_reload(item, gun.shot)
        end
    end
    if rounds ~= ComponentGetValue2(var, "value_int") then
        ComponentSetValue2(var, "value_int", rounds)
    end

    if not was_hint_shown then
        was_hint_shown = true
        GamePrint("Press " .. get_key_name() .. " to reload your gun")
    end
    if reload == nil and rounds < max and should_reload(magazine, rounds) then
        start_reload(item, gun.shot)
    end
    -- The shells that are already in the gun can be used at any time.
    if rounds == 0 or (reload ~= nil and not magazine.shells) then
        fitting.block_shots(item, BLOCK_FRAMES)
    end
    limit_shots(item)
    if not ctx.is_inventory_open then
        draw(gun, rounds)
    end
end

return magazines
