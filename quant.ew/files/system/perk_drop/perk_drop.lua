-- Shows the perks of the local player in the lower right corner, at all times. Pointing at one opens a window with a
-- button that drops it at once: there is no question before that and no setting for it, the user asked for that.
--
-- The game doesn't tell where it draws icons of perks, so they are hidden there and drawn here instead.

local perk_fns = dofile_once("mods/quant.ew/files/core/perk_fns.lua")
local perk_removal = dofile_once("mods/quant.ew/files/core/perk_removal.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")

local module = {}

local CHECK_INTERVAL = 20
-- The first perk is in the corner, the others are above it. The next column is left of it.
local ICON = 18
local RIGHT, BOTTOM = 4, 18
-- Status effects of the game are above that.
local COLUMN_PART = 0.6

local WIDTH = 170
local MARGIN = 6
local LINE = 11
-- The window stays open for a moment, so that the cursor can get to the button.
local STAY_FRAMES = 20

-- Widgets need the same id in every frame, or the game loses track of them. Icons have the ones after these.
local WINDOW_ID, BUTTON_ID = 1, 2
local LAST_ID = 2

local LEFT_MOUSE_BUTTON = 1

local gui = GuiCreate()

-- List of { perk, count }, in the order of the game's list.
local perks = {}
local next_check = 0
-- Id of the perk with an open window.
local selected
local hovered_frame = 0

local function draw_text(x, y, text, is_gray)
    GuiZSetForNextWidget(gui, -21)
    if is_gray then
        GuiColorSetForNextWidget(gui, 0.7, 0.7, 0.7, 1)
    end
    GuiText(gui, x, y, text)
end

local function is_last_hovered()
    local _, _, is_hovered = GuiGetPreviousWidgetInfo(gui)
    return is_hovered
end

-- Splits a text into lines that fit into the window.
local function wrap(text)
    local lines, line = {}, nil
    for word in string.gmatch(text, "%S+") do
        local longer = line and line .. " " .. word or word
        if line ~= nil and GuiGetTextDimensions(gui, longer) > WIDTH - 2 * MARGIN then
            table.insert(lines, line)
            line = word
        else
            line = longer
        end
    end
    table.insert(lines, line)
    return lines
end

local function hide_icons_of_game(player)
    for _, icon in ipairs(perk_removal.get_icons(player)) do
        if ComponentGetValue2(icon.component, "display_in_hud") then
            ComponentSetValue2(icon.component, "display_in_hud", false)
        end
    end
end

local function update_perks(player)
    next_check = GameGetFrameNum() + CHECK_INTERVAL
    local counts = perk_removal.get_real_counts(perk_fns.get_my_perks())
    perks = {}
    for _, perk in ipairs(perk_list) do
        local count = counts[perk.id] or 0
        if count > 0 then
            table.insert(perks, { perk = perk, count = count })
        end
    end
    hide_icons_of_game(player)
end

local function drop(player, perk)
    if perk_removal.discard(perk.id, perk_fns.get_my_perks()) then
        GamePrint("Dropped " .. GameTextGetTranslatedOrNot(perk.ui_name))
        GamePlaySound("data/audio/Desktop/ui.bank", "ui/item_move_over_new_slot", GameGetCameraPos())
    end
    selected = nil
    update_perks(player)
end

local function get_position(i, screen_w, screen_h)
    local rows = math.max(1, math.floor(screen_h * COLUMN_PART / ICON))
    local column, row = math.floor((i - 1) / rows), (i - 1) % rows
    return screen_w - RIGHT - (column + 1) * ICON, screen_h - BOTTOM - (row + 1) * ICON
end

-- The window is left of the icon, with the button right next to it. Returns where the window is, if the cursor is in
-- it, and if the button was clicked.
local function draw_window(entry, icon_x, icon_y)
    local title = wrap(GameTextGetTranslatedOrNot(entry.perk.ui_name) .. (entry.count > 1 and " x" .. entry.count or ""))
    local lines = wrap(GameTextGetTranslatedOrNot(entry.perk.ui_description))
    local h = (#title + #lines + 1) * LINE + 2 * MARGIN + 2
    local x, y = icon_x - WIDTH, math.max(4, icon_y + ICON - h)

    GuiZSetForNextWidget(gui, -20)
    GuiOptionsAddForNextWidget(gui, GUI_OPTION.ForceFocusable)
    GuiImageNinePiece(gui, WINDOW_ID, x, y, WIDTH, h)
    local is_hovered = is_last_hovered()

    local text_y = y + MARGIN
    for _, line in ipairs(title) do
        draw_text(x + MARGIN, text_y, line)
        text_y = text_y + LINE
    end
    for _, line in ipairs(lines) do
        draw_text(x + MARGIN, text_y, line, true)
        text_y = text_y + LINE
    end
    local text = "[Drop it]"
    GuiZSetForNextWidget(gui, -21)
    local is_clicked =
        GuiButton(gui, BUTTON_ID, x + WIDTH - MARGIN - GuiGetTextDimensions(gui, text), text_y + 2, text)
    is_hovered = is_last_hovered() or is_hovered
    return { x = x, y = y, w = WIDTH, h = h }, is_hovered, is_clicked
end

local function is_covered(window, x, y)
    return window ~= nil
        and x < window.x + window.w
        and x + ICON > window.x
        and y < window.y + window.h
        and y + ICON > window.y
end

-- Clicks in the window shouldn't shoot.
local function block_shots(player)
    local item = player_fns.get_active_held_item(player)
    if
        item ~= nil
        and item ~= 0
        and EntityGetIsAlive(item)
        and EntityGetFirstComponentIncludingDisabled(item, "AbilityComponent") ~= nil
    then
        fitting.block_shots(item)
    end
end

local function draw(player)
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)
    local screen_w, screen_h = GuiGetScreenDimensions(gui)
    local frame = GameGetFrameNum()

    local window, is_window_hovered, dropped
    for i, entry in ipairs(perks) do
        if entry.perk.id == selected then
            local x, y = get_position(i, screen_w, screen_h)
            local is_clicked
            window, is_window_hovered, is_clicked = draw_window(entry, x, y)
            dropped = is_clicked and entry.perk or nil
        end
    end
    if is_window_hovered then
        hovered_frame = frame
        block_shots(player)
    end

    -- Aiming at something behind the icons during a fight doesn't open windows.
    local can_open = not is_window_hovered and not InputIsMouseButtonDown(LEFT_MOUSE_BUTTON)
    for i, entry in ipairs(perks) do
        local x, y = get_position(i, screen_w, screen_h)
        if not is_covered(window, x, y) then
            GuiZSetForNextWidget(gui, 10)
            GuiImageButton(gui, LAST_ID + i, x, y, "", entry.perk.ui_icon)
            if is_last_hovered() and (can_open or selected == entry.perk.id) then
                selected = entry.perk.id
                hovered_frame = frame
            end
            if entry.count > 1 then
                GuiZSetForNextWidget(gui, 9)
                GuiText(gui, x + 8, y + 8, "x" .. entry.count)
            end
        end
    end

    if dropped ~= nil then
        drop(player, dropped)
    elseif frame - hovered_frame > STAY_FRAMES then
        selected = nil
    end
end

function module.on_world_update()
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    if ctx.is_texting or not player_fns.is_my_player_in_control() then
        selected = nil
        return
    end
    dofile_once("data/scripts/perks/perk.lua")
    local player = ctx.my_player.entity
    if GameGetFrameNum() >= next_check then
        update_perks(player)
    end
    draw(player)
end

return module
