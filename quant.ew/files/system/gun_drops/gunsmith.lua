-- A menu to buy attachments for the gun in your hand.
-- Only the wallet of the local player is changed here, player_sync takes care of shared gold.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local gunsmith = {}

local DEFAULT_KEY = 5 -- B

-- How much of the price is returned when an attachment is removed.
local REFUND = 0.5

local WIDTH = 440
local HEIGHT = 208
local LEFT_WIDTH = 112
local CATEGORY_HEIGHT = 26
local ROW_HEIGHT = 23

local WHITE = { 1, 1, 1 }
local GRAY = { 0.6, 0.6, 0.6 }
local YELLOW = { 1, 0.85, 0.4 }
local RED = { 0.9, 0.45, 0.4 }

-- The game may need some time to notice that the gun is different, there is no gun in the hand until then.
local MAX_MISSING_FRAMES = 10
-- Clicks in the menu shouldn't shoot. A bit longer than a frame, so the last click doesn't do it either.
local BLOCK_FRAMES = 10

local gui = GuiCreate()

local is_open = false
local missing_frames = 0
local selected = parts.CATEGORIES[1].id
local was_hint_shown = false

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_gunsmith") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_held_gun()
    if not player_fns.is_my_player_in_control() then
        return
    end
    local item = player_fns.get_active_held_item(ctx.my_player.entity)
    if item ~= nil and item ~= 0 and EntityGetIsAlive(item) and fitting.is_customizable(item) then
        return item
    end
end

local function block_shots(gun)
    local ability = EntityGetFirstComponentIncludingDisabled(gun, "AbilityComponent")
    local until_frame = GameGetFrameNum() + BLOCK_FRAMES
    for _, field in ipairs({ "mNextFrameUsable", "mReloadNextFrameUsable" }) do
        if ComponentGetValue2(ability, field) < until_frame then
            ComponentSetValue2(ability, field, until_frame)
        end
    end
end

local function get_wallet()
    return EntityGetFirstComponentIncludingDisabled(ctx.my_player.entity, "WalletComponent")
end

local function get_money()
    local wallet = get_wallet()
    return wallet and ComponentGetValue2(wallet, "money") or 0
end

local function pay(price)
    ComponentSetValue2(get_wallet(), "money", get_money() - price)
end

local function get_refund(attachment)
    return math.floor(attachment.price * REFUND)
end

-- What has to be paid for it, the attachment that it replaces is returned.
local function get_cost(state, attachment)
    local installed = state.attachments[attachment.category]
    return attachment.price - (installed and get_refund(installed.info) or 0)
end

local function buy(gun, attachment)
    local cost = get_cost(fitting.inspect(gun), attachment)
    if get_wallet() == nil or get_money() < cost or not fitting.install(gun, attachment) then
        return
    end
    pay(cost)
    local x, y = EntityGetTransform(ctx.my_player.entity)
    GamePlaySound("data/audio/Desktop/event_cues.bank", "event_cues/goldnugget/create", x, y)
    CrossCall("ew_api_force_send_inventory")
end

local function remove(gun, attachment)
    if get_wallet() == nil then
        return
    end
    fitting.remove(gun, attachment.category)
    pay(-get_refund(attachment))
    CrossCall("ew_api_force_send_inventory")
end

local last_id

local function new_id()
    last_id = last_id + 1
    return last_id
end

local function draw_text(x, y, text, color)
    GuiZSetForNextWidget(gui, 9)
    GuiColorSetForNextWidget(gui, color[1], color[2], color[3], 1)
    GuiText(gui, x, y, text)
end

local function draw_text_right(right, y, text, color)
    draw_text(right - GuiGetTextDimensions(gui, text), y, text, color)
end

local function draw_button(x, y, text, color)
    GuiZSetForNextWidget(gui, 8)
    GuiColorSetForNextWidget(gui, color[1], color[2], color[3], 1)
    return GuiButton(gui, new_id(), x, y, text)
end

local function draw_button_right(right, y, text, color)
    return draw_button(right - GuiGetTextDimensions(gui, text), y, text, color)
end

local function draw_categories(state, x, y)
    for i, category in ipairs(parts.CATEGORIES) do
        local row_y = y + (i - 1) * CATEGORY_HEIGHT
        local is_selected = category.id == selected
        if draw_button(x, row_y, (is_selected and "> " or "") .. category.name, is_selected and YELLOW or WHITE) then
            selected = category.id
        end
        local installed = state.attachments[category.id]
        draw_text(x + 6, row_y + 10, installed and installed.info.name or "empty", GRAY)
    end
end

-- Returns a function if something was clicked. The gun can't be changed while it's being drawn.
local function draw_attachment(state, attachment, x, y, right)
    GuiZSetForNextWidget(gui, 9)
    GuiImage(gui, new_id(), x, y + 1, attachment.icon, 1, 1, 1)
    x = x + 20

    local installed = state.attachments[attachment.category]
    local is_installed = installed ~= nil and installed.info.id == attachment.id
    draw_text(x, y, attachment.name .. " (" .. attachment.points .. " points)", is_installed and YELLOW or WHITE)
    draw_text(x, y + 10, parts.describe(attachment), GRAY)

    if is_installed then
        if draw_button_right(right, y, "[Remove: get " .. get_refund(attachment) .. " gold]", WHITE) then
            return remove
        end
        return
    end
    local problem, amount = fitting.get_problem(state, attachment)
    local cost = get_cost(state, attachment)
    if problem == "points" then
        draw_text_right(right, y, amount .. " points too many", RED)
    elseif problem == "slots" then
        draw_text_right(right, y, "No free slot", RED)
    elseif get_money() < cost then
        draw_text_right(right, y, cost .. " gold", RED)
    else
        local text = "[Buy: " .. cost .. " gold]"
        if installed ~= nil then
            text = cost >= 0 and "[Swap: " .. cost .. " gold]" or "[Swap: get " .. -cost .. " gold]"
        end
        if draw_button_right(right, y, text, WHITE) then
            return buy
        end
    end
end

local function draw(gun)
    last_id = 0
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)
    local state = fitting.inspect(gun)
    local screen_w, screen_h = GuiGetScreenDimensions(gui)
    local width = math.min(WIDTH, screen_w - 16)
    local left, top = (screen_w - width) / 2, (screen_h - HEIGHT) / 2
    local right, bottom = left + width - 6, top + HEIGHT
    GuiZSetForNextWidget(gui, 10)
    GuiImageNinePiece(gui, new_id(), left, top, width, HEIGHT)

    draw_text(left + 6, top + 4, (EZWand(gun):GetName()), YELLOW)
    local used_slots = state.slots - #state.free_slots
    local summary = string.format(
        "Points %d/%d   Slots %d/%d   Gold %d",
        state.points,
        parts.POINTS,
        used_slots,
        state.slots,
        get_money()
    )
    draw_text_right(right, top + 4, summary, WHITE)

    draw_categories(state, left + 6, top + 22)

    local clicked, clicked_attachment
    for i, attachment in ipairs(parts.ATTACHMENTS[selected]) do
        local y = top + 22 + (i - 1) * ROW_HEIGHT
        local action = draw_attachment(state, attachment, left + LEFT_WIDTH, y, right)
        if action ~= nil then
            clicked, clicked_attachment = action, attachment
        end
    end

    draw_text(left + 6, bottom - 13, "Each attachment takes one slot. Removing it returns half of its price.", GRAY)
    if draw_button_right(right, bottom - 13, "[Close]", WHITE) then
        is_open = false
    end
    if clicked ~= nil then
        clicked(gun, clicked_attachment)
    end
end

function gunsmith.update()
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    local key = get_key()
    local gun = get_held_gun()
    if gun ~= nil and not was_hint_shown then
        was_hint_shown = true
        local key_name = key == DEFAULT_KEY and "B" or "your gun attachments button"
        GamePrint("Press " .. key_name .. " to buy attachments for your gun")
    end
    if ctx.is_texting or ctx.is_inventory_open then
        is_open = false
        return
    end
    if InputIsKeyJustDown(key) then
        if is_open then
            is_open = false
        elseif gun ~= nil then
            is_open = true
            missing_frames = 0
        elseif player_fns.is_my_player_in_control() then
            GamePrint("Take a gun from an enemy into your hand to buy attachments for it")
        end
    end
    if not is_open then
        return
    end
    if gun == nil then
        missing_frames = missing_frames + 1
        if missing_frames > MAX_MISSING_FRAMES then
            is_open = false
        end
        return
    end
    missing_frames = 0
    block_shots(gun)
    draw(gun)
end

return gunsmith
