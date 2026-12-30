-- A window for getting rid of perks. Its button is shown while the inventory is open.

local perk_fns = dofile_once("mods/quant.ew/files/core/perk_fns.lua")
local perk_removal = dofile_once("mods/quant.ew/files/core/perk_removal.lua")

local perk_discard = {}

local WIDTH = 230
local MARGIN = 8
local ICON = 20
local LINE = 11
local PER_ROW = math.floor((WIDTH - 2 * MARGIN) / ICON)

local gui = GuiCreate()
local last_id = 0
local is_open = false
-- Id of the perk that was clicked, it's only removed after asking.
local selected

local function new_id()
    last_id = last_id + 1
    return last_id
end

local function draw_text(x, y, text, is_gray)
    GuiZSetForNextWidget(gui, -21)
    if is_gray then
        GuiColorSetForNextWidget(gui, 0.7, 0.7, 0.7, 1)
    end
    GuiText(gui, x, y, text)
end

local function draw_button(x, y, text)
    GuiZSetForNextWidget(gui, -21)
    return GuiButton(gui, new_id(), x, y, text)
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

-- Returns a list of { perk, count }, in the order of the game's list.
local function get_perks()
    local counts = perk_removal.get_real_counts(perk_fns.get_my_perks())
    local perks = {}
    for _, perk in ipairs(perk_list) do
        local count = counts[perk.id] or 0
        if count > 0 and perk_removal.is_possible(perk.id) then
            table.insert(perks, { perk = perk, count = count })
        end
    end
    return perks
end

local function find(perks, perk_id)
    for _, entry in ipairs(perks) do
        if entry.perk.id == perk_id then
            return entry
        end
    end
end

local function discard(entry)
    if perk_removal.discard(entry.perk.id, perk_fns.get_my_perks()) then
        GamePrint("Discarded " .. GameTextGetTranslatedOrNot(entry.perk.ui_name))
        GamePlaySound("data/audio/Desktop/ui.bank", "ui/item_move_over_new_slot", GameGetCameraPos())
    end
end

local function draw_icons(perks, x, y)
    for i, entry in ipairs(perks) do
        local icon_x = x + (i - 1) % PER_ROW * ICON
        local icon_y = y + math.floor((i - 1) / PER_ROW) * ICON
        GuiZSetForNextWidget(gui, -21)
        local name = GameTextGetTranslatedOrNot(entry.perk.ui_name)
        if GuiImageButton(gui, new_id(), icon_x, icon_y, "", entry.perk.ui_icon) then
            selected = entry.perk.id
        end
        GuiTooltip(gui, name, "Click to discard it")
        if entry.count > 1 then
            draw_text(icon_x + 10, icon_y + 9, "x" .. entry.count)
        end
    end
end

local function draw_window(screen_w, screen_h)
    local perks = get_perks()
    local entry = selected ~= nil and find(perks, selected) or nil
    local lines = {}
    if entry ~= nil then
        lines = wrap(GameTextGetTranslatedOrNot(entry.perk.ui_description))
    end
    local rows = math.max(1, math.ceil(#perks / PER_ROW))
    local details = entry ~= nil and (#lines + 3) * LINE or LINE
    local h = 2 * MARGIN + LINE + 4 + rows * ICON + details + LINE
    local x, y = (screen_w - WIDTH) / 2, (screen_h - h) / 2
    GuiZSetForNextWidget(gui, -20)
    GuiImageNinePiece(gui, new_id(), x, y, WIDTH, h)
    x, y = x + MARGIN, y + MARGIN
    draw_text(x, y, "Discard a perk")
    if draw_button(x + WIDTH - 2 * MARGIN - 35, y, "[Close]") then
        is_open = false
    end
    y = y + LINE + 4

    if #perks == 0 then
        draw_text(x, y, "You have no perks that can be discarded.", true)
        return
    end
    draw_icons(perks, x, y)
    y = y + rows * ICON + 4
    if entry == nil then
        draw_text(x, y, "Click on a perk to discard it.", true)
        return
    end
    local name = GameTextGetTranslatedOrNot(entry.perk.ui_name)
    draw_text(x, y, name .. (entry.count > 1 and " (one of " .. entry.count .. ")" or ""))
    for i, line in ipairs(lines) do
        draw_text(x, y + i * LINE, line, true)
    end
    y = y + (#lines + 1) * LINE + 2
    draw_text(x, y, "You don't get anything for it.", true)
    y = y + LINE
    if draw_button(x, y, "[Discard it]") then
        discard(entry)
        selected = nil
    end
    if draw_button(x + 90, y, "[Keep it]") then
        selected = nil
    end
end

-- `player` is nil if they can't do anything now.
function perk_discard.update(player)
    GuiStartFrame(gui)
    if player == nil or not ctx.is_inventory_open or ctx.is_texting then
        is_open = false
        selected = nil
        return
    end
    dofile_once("data/scripts/perks/perk.lua")
    last_id = 0
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)
    local screen_w, screen_h = GuiGetScreenDimensions(gui)
    if is_open then
        draw_window(screen_w, screen_h)
        return
    end
    local text = "[Discard perks]"
    if draw_button((screen_w - GuiGetTextDimensions(gui, text)) / 2, screen_h - 16, text) then
        is_open = true
    end
end

return perk_discard
