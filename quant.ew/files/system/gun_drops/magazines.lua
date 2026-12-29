-- Rounds of the pistol, the SMG and the revolver. They are counted by whoever holds the gun: shots that aren't fired
-- there aren't sent to others either.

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

local gui = GuiCreate()

-- Reload that is going on: `gun`, `start` and `finish` in frames.
local reload
local last_shot_frame = -1
local was_hint_shown = false

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_reload") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_key_name()
    return get_key() == DEFAULT_KEY and "R" or "your reload button"
end

-- Returns the shot that is in the gun and how many rounds the magazine holds. There is nothing if it has no magazine.
local function get_magazine(gun)
    local shot
    local percent = 100
    for _, card in ipairs(EntityGetAllChildren(gun) or {}) do
        local action = EntityGetFirstComponentIncludingDisabled(card, "ItemActionComponent")
        if action ~= nil then
            local id = ComponentGetValue2(action, "action_id")
            local card_shot = parts.get_shot(id)
            if card_shot ~= nil and card_shot.magazine ~= nil then
                shot = card_shot
            else
                local attachment = parts.get_attachment(id)
                percent = percent + (attachment and attachment.effects.rounds or 0)
            end
        end
    end
    if shot ~= nil then
        return shot, math.floor(shot.magazine.rounds * percent / 100)
    end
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
    local shot, max = get_magazine(item)
    if shot ~= nil then
        return item, shot, max
    end
end

local function play_sound(event)
    local x, y = EntityGetTransform(ctx.my_player.entity)
    GamePlaySound("data/audio/Desktop/ui.bank", event, x, y)
end

local function start_reload(gun, shot)
    local frame = GameGetFrameNum()
    reload = { gun = gun, start = frame, finish = frame + math.floor(shot.magazine.reload / magazines.reload_speed) }
    play_sound("ui/item_move_over_new_slot")
end

-- Called right after the local player shoots something, for every projectile of the shot.
function magazines.on_shot(projectile)
    local frame = GameGetFrameNum()
    if frame == last_shot_frame then
        return
    end
    local gun, shot, max = get_held_gun()
    -- Other spells that were put into the gun don't need rounds.
    if gun == nil or EntityGetFilename(projectile) ~= dir .. shot.projectile .. ".xml" then
        return
    end
    last_shot_frame = frame
    local var = get_rounds_var(gun, max)
    local rounds = math.max(0, math.min(max, ComponentGetValue2(var, "value_int")) - 1)
    ComponentSetValue2(var, "value_int", rounds)
    if rounds == 0 then
        fitting.block_shots(gun, BLOCK_FRAMES)
    end
end

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw(shot, rounds, max)
    local text = rounds .. "/" .. max
    local r, g, b = 1, 1, 1
    if reload ~= nil then
        local done = (GameGetFrameNum() - reload.start) / math.max(1, reload.finish - reload.start)
        text = "Reloading " .. math.floor(done * 100) .. "%"
        r, g, b = 1, 0.85, 0.4
    elseif rounds == 0 then
        text = "Empty, press " .. get_key_name()
        r, g, b = 1, 0.4, 0.35
    elseif rounds <= max * LOW_ROUNDS then
        r, g, b = 1, 0.65, 0.3
    end
    local x, y = EntityGetTransform(ctx.my_player.entity)
    local gui_x, gui_y = world2gui(x, y + 7)
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiZSetForNextWidget(gui, 11)
    GuiColorSetForNextWidget(gui, r, g, b, 0.9)
    GuiText(gui, gui_x - GuiGetTextDimensions(gui, text) / 2, gui_y, text)
end

function magazines.update()
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    local gun, shot, max = get_held_gun()
    if gun == nil then
        reload = nil
        return
    end
    if reload ~= nil and reload.gun ~= gun then
        reload = nil
    end

    local var = get_rounds_var(gun, max)
    -- There can be too many if a bigger magazine was removed.
    local rounds = math.min(max, ComponentGetValue2(var, "value_int"))
    if reload ~= nil and GameGetFrameNum() >= reload.finish then
        reload = nil
        rounds = max
        play_sound("ui/item_equipped")
    end
    if rounds ~= ComponentGetValue2(var, "value_int") then
        ComponentSetValue2(var, "value_int", rounds)
    end

    if not was_hint_shown then
        was_hint_shown = true
        GamePrint("Press " .. get_key_name() .. " to reload your gun")
    end
    if reload == nil and rounds < max then
        local wants_to = not ctx.is_texting and InputIsKeyJustDown(get_key())
        if wants_to or (rounds == 0 and not shot.magazine.manual) then
            start_reload(gun, shot)
        end
    end
    if reload ~= nil or rounds == 0 then
        fitting.block_shots(gun, BLOCK_FRAMES)
    end
    if not ctx.is_inventory_open then
        draw(shot, rounds, max)
    end
end

return magazines
