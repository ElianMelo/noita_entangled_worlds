-- Several cards next to each other, the player picks one of them. They can also be hidden to decide later.
--
-- Cards are tables, everything but the button is optional:
--   title: name of the thing
--   image: its picture, drawn with `image_scale` (2 if it's missing)
--   stats: list of { icon, text }
--   icons: list of files with a size of 16x16
--   lines: list of texts, long ones are split
--   extra_icons: same as icons, but below the lines
--   button: text of the button

local card_menu = {}
card_menu.__index = card_menu

local CARD_WIDTH = 116
local CARD_GAP = 6
local TOP = 64
local LINE = 11
local ICON_SIZE = 14
local IMAGE_HEIGHT = 28
local MARGIN = 5

function card_menu.new()
    return setmetatable({ gui = GuiCreate(), is_folded = false, last_id = 0 }, card_menu)
end

function card_menu:new_id()
    self.last_id = self.last_id + 1
    return self.last_id
end

function card_menu:draw_image(x, y, file, scale)
    GuiZSetForNextWidget(self.gui, 9)
    GuiImage(self.gui, self:new_id(), x, y, file, 1, scale, scale)
end

function card_menu:draw_text(x, y, text)
    GuiZSetForNextWidget(self.gui, 9)
    GuiText(self.gui, x, y, text)
end

function card_menu:draw_centered_text(center_x, y, text)
    self:draw_text(center_x - GuiGetTextDimensions(self.gui, text) / 2, y, text)
end

function card_menu:draw_centered_button(center_x, y, text)
    local w = GuiGetTextDimensions(self.gui, text)
    GuiZSetForNextWidget(self.gui, 8)
    return GuiButton(self.gui, self:new_id(), center_x - w / 2, y, text)
end

-- Splits a text into lines that aren't wider than `w`.
function card_menu:wrap(text, w)
    local lines = {}
    local line
    for word in string.gmatch(text, "%S+") do
        local longer = line and line .. " " .. word or word
        if line ~= nil and GuiGetTextDimensions(self.gui, longer) > w then
            table.insert(lines, line)
            line = word
        else
            line = longer
        end
    end
    table.insert(lines, line)
    return lines
end

function card_menu:wrap_all(texts, w)
    local lines = {}
    for _, text in ipairs(texts or {}) do
        for _, line in ipairs(self:wrap(text, w)) do
            table.insert(lines, line)
        end
    end
    return lines
end

local function get_icons_per_row(w)
    return math.max(1, math.floor((w - 8) / ICON_SIZE))
end

-- Draws nothing if `y` is nil. Returns how high they are.
function card_menu:draw_icons(icons, x, y, w)
    if icons == nil or #icons == 0 then
        return 0
    end
    local per_row = get_icons_per_row(w)
    if y ~= nil then
        for i, icon in ipairs(icons) do
            local icon_x = x + MARGIN + (i - 1) % per_row * ICON_SIZE
            self:draw_image(icon_x, y + math.floor((i - 1) / per_row) * ICON_SIZE, icon, 0.75)
        end
    end
    return math.ceil(#icons / per_row) * ICON_SIZE
end

-- Draws nothing if `y` is nil. Returns how high everything above the button is.
function card_menu:draw_content(card, x, y, w)
    local h = 4
    if card.title ~= nil then
        for _, line in ipairs(self:wrap(card.title, w - 2 * MARGIN)) do
            if y ~= nil then
                self:draw_centered_text(x + w / 2, y + h, line)
            end
            h = h + LINE
        end
    end
    if card.image ~= nil then
        if y ~= nil then
            local scale = card.image_scale or 2
            local image_w, image_h = GuiGetImageDimensions(self.gui, card.image, scale)
            self:draw_image(x + (w - image_w) / 2, y + h + (IMAGE_HEIGHT - 6 - image_h) / 2, card.image, scale)
        end
        h = h + IMAGE_HEIGHT - 2
    end
    if card.stats ~= nil then
        for i, stat in ipairs(card.stats) do
            local column, row = (i - 1) % 2, math.floor((i - 1) / 2)
            if y ~= nil then
                local stat_x = x + MARGIN + column * w / 2
                self:draw_image(stat_x, y + h + row * LINE + 1, stat[1], 1)
                self:draw_text(stat_x + 11, y + h + row * LINE, stat[2])
            end
        end
        h = h + math.ceil(#card.stats / 2) * LINE + 2
    end
    h = h + self:draw_icons(card.icons, x, y and y + h, w)
    for _, line in ipairs(self:wrap_all(card.lines, w - 2 * MARGIN)) do
        if y ~= nil then
            self:draw_text(x + MARGIN, y + h, line)
        end
        h = h + LINE
    end
    h = h + self:draw_icons(card.extra_icons, x, y and y + h, w)
    return h
end

-- Has to be called on every frame, also when there is nothing to show. It removes what was shown before.
function card_menu:start_frame()
    GuiStartFrame(self.gui)
    self.last_id = 0
end

-- Returns the index of the card that was picked, or "skip". `can_skip` adds a button for that, it can be its text.
function card_menu:draw(title, cards, can_skip)
    GuiOptionsAdd(self.gui, GUI_OPTION.NoPositionTween)
    local screen_w = GuiGetScreenDimensions(self.gui)
    local center = screen_w / 2
    if self.is_folded then
        if self:draw_centered_button(center, TOP - 14, "[" .. title .. "]") then
            self.is_folded = false
        end
        return
    end

    local n = #cards
    local w = math.min(CARD_WIDTH, (screen_w - 20 - (n - 1) * CARD_GAP) / n)
    local content_h = 0
    for _, card in ipairs(cards) do
        content_h = math.max(content_h, self:draw_content(card, 0, nil, w))
    end
    local h = content_h + 16
    self:draw_centered_text(center, TOP - 14, title)
    local left = (screen_w - n * w - (n - 1) * CARD_GAP) / 2
    local picked
    for i, card in ipairs(cards) do
        local x = left + (i - 1) * (w + CARD_GAP)
        GuiZSetForNextWidget(self.gui, 10)
        GuiImageNinePiece(self.gui, self:new_id(), x, TOP, w, h)
        self:draw_content(card, x, TOP, w)
        if self:draw_centered_button(x + w / 2, TOP + h - 12, card.button) then
            picked = i
        end
    end
    local bottom = TOP + h + 6
    if self:draw_centered_button(can_skip and center - 50 or center, bottom, "[Decide later]") then
        self.is_folded = true
    end
    local skip_text = type(can_skip) == "string" and can_skip or "[No, thanks]"
    if can_skip and self:draw_centered_button(center + 50, bottom, skip_text) then
        return "skip"
    end
    return picked
end

return card_menu
