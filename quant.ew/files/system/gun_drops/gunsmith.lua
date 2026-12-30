-- A menu to buy more damage and attachments for the gun in your hand, or parts for your melee weapon or horse. Animals
-- of druids only get more damage and health.
-- Only the wallet of the local player is changed here, player_sync takes care of shared gold.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local stages = dofile_once("mods/quant.ew/files/core/stages.lua")
local class_info = dofile_once("mods/quant.ew/files/system/classes/info.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local gun_kit = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local gunsmith = {}

local DEFAULT_KEY = 5 -- B

-- How much of the price is returned when an attachment is removed.
local REFUND = 0.5

local WIDTH = 490
local HEIGHT = 208
local LEFT_WIDTH = 112
local CATEGORY_HEIGHT = 24
local ROW_HEIGHT = 23

local WHITE = { 1, 1, 1 }
local GRAY = { 0.6, 0.6, 0.6 }
local YELLOW = { 1, 0.85, 0.4 }
local RED = { 0.9, 0.45, 0.4 }

-- The game may need some time to notice that the gun is different, there is no gun in the hand until then.
local MAX_MISSING_FRAMES = 10

local gui = GuiCreate()

local is_open = false
local missing_frames = 0
-- The first entry of the list, the others are categories of parts.
local DAMAGE = "damage"
-- Damage in the game's files is this much smaller than what players see.
local HP = 25
-- The furthest that this player has got. It stays with the world, going back up doesn't change it.
local REACHED = "ew_reached_stage"
local REACHED_INTERVAL = 60

-- Id of the category that is shown.
local selected = DAMAGE
-- kit -> true
local was_hint_shown = {}

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_gunsmith") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_held_gun()
    if not player_fns.is_my_player_in_control() then
        return
    end
    local item = player_fns.get_active_held_item(ctx.my_player.entity)
    if item ~= nil and item ~= 0 and EntityGetIsAlive(item) then
        local kit = fitting.get_kit(item)
        if kit ~= nil then
            return item, kit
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

---- More damage

local function get_reached_stage()
    return tonumber(GlobalsGetValue(REACHED, "0")) or 0
end

local function update_reached_stage()
    if GameGetFrameNum() % REACHED_INTERVAL ~= 0 or not player_fns.is_my_player_in_control() then
        return
    end
    local stage = stages.of_entity(ctx.my_player.entity)
    if stage > get_reached_stage() then
        GlobalsSetValue(REACHED, tostring(stage))
    end
end

local function has_discount(kit)
    return ctx.proxy_opt.classes and ctx.my_player.class == kit.CLASS
end

-- Returns nil if it already has the best level.
local function get_level_price(kit, level)
    local price = item_level.get_price(level)
    if price ~= nil and has_discount(kit) then
        price = math.floor(price * (1 - class_info.UPGRADE_DISCOUNT / 100) + 0.5)
    end
    return price
end

-- What players see. Elements and parts count, but not what depends on who is hit.
local function get_damage(gun, state, level)
    local percent = 0
    for _, attachment in pairs(state.attachments) do
        percent = percent + (attachment.info.effects.damage or 0)
    end
    for _, card in ipairs(fitting.get_cards(gun)) do
        local element = gun_kit.get_element(card.id)
        percent = percent + (element and element.effects.damage or 0)
    end
    local damage = state.kit.get_damage(state.core.id) * (1 + percent / 100)
    return damage * item_level.get_multiplier(level) * HP
end

local function buy_level(gun)
    local _, kit = fitting.get_core(gun)
    local level = item_level.get(gun)
    local price = get_level_price(kit, level)
    if
        price == nil
        or level >= item_level.get_limit(get_reached_stage())
        or get_wallet() == nil
        or get_money() < price
    then
        return
    end
    pay(price)
    item_level.set(gun, level + 1)
    fitting.add_slot(gun)
    local wand = EZWand(gun)
    local name = string.gsub(wand:GetName(), "Lv%.%d+", "Lv." .. level + 1)
    wand:SetName(name, true)
    local x, y = EntityGetTransform(ctx.my_player.entity)
    GamePlaySound("data/audio/Desktop/event_cues.bank", "event_cues/goldnugget/create", x, y)
    CrossCall("ew_api_force_send_inventory")
end

---- Window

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

local function draw_category(id, name, text, x, y)
    local is_selected = id == selected
    if draw_button(x, y, (is_selected and "> " or "") .. name, is_selected and YELLOW or WHITE) then
        selected = id
    end
    draw_text(x + 6, y + 10, text, GRAY)
end

local function draw_categories(state, level, x, y)
    draw_category(DAMAGE, "Damage", "level " .. level, x, y)
    for i, category in ipairs(state.kit.CATEGORIES) do
        local installed = state.attachments[category.id]
        local text = installed and installed.info.name or "empty"
        draw_category(category.id, category.name, text, x, y + i * CATEGORY_HEIGHT)
    end
end

-- `more_slots` is how many of them the level would add.
local function get_level_text(gun, state, level, more_slots)
    local slots = math.max(state.slots, math.min(item_level.MAX_SLOTS - fitting.RESERVED_SLOTS, state.slots + more_slots))
    return string.format("Level %d: %.1f damage, %d free slots", level, get_damage(gun, state, level), slots)
end

-- Returns a function if something was clicked.
local function draw_damage(gun, state, level, x, y, right)
    local price = get_level_price(state.kit, level)
    local limit = item_level.get_limit(get_reached_stage())
    draw_text(x, y, get_level_text(gun, state, level, 0), YELLOW)

    y = y + ROW_HEIGHT
    local clicked
    if price == nil then
        draw_text(x, y, "This is the best level.", WHITE)
    else
        draw_text(x, y, get_level_text(gun, state, level + 1, 1), WHITE)
        if level >= limit then
            draw_text_right(right, y, "Leave a Holy Mountain first", RED)
        elseif get_money() < price then
            draw_text_right(right, y, price .. " gold", RED)
        elseif draw_button_right(right, y, "[Buy: " .. price .. " gold]", WHITE) then
            clicked = buy_level
        end
    end

    y = y + ROW_HEIGHT + 4
    local growth = string.format("Every level adds %.0f%% of the damage of level 1", item_level.GROWTH * 100)
    local lines = {
        growth .. ", and one more slot.",
        "There can't be more than " .. item_level.MAX_SLOTS - fitting.RESERVED_SLOTS .. " slots. Levels can't be sold again.",
        "You can go up to level " .. limit .. " now, and one further after every Holy Mountain.",
        "Weapons that you find later start with higher levels, and have more slots.",
    }
    if class_info.get_form(state.core.id) ~= nil then
        local more_health = class_info.FORM_HEALTH_GROWTH * 100
        table.insert(lines, 3, string.format("The animal also gets %.0f%% more health.", more_health))
    end
    if has_discount(state.kit) then
        table.insert(lines, "Your class pays " .. class_info.UPGRADE_DISCOUNT .. "% less for this.")
    end
    for i, line in ipairs(lines) do
        draw_text(x, y + (i - 1) * 12, line, GRAY)
    end
    return clicked
end

-- Returns a function if something was clicked. The gun can't be changed while it's being drawn.
local function draw_attachment(state, attachment, x, y, right)
    GuiZSetForNextWidget(gui, 9)
    GuiImage(gui, new_id(), x, y + 1, attachment.icon, 1, 1, 1)
    x = x + 20

    local installed = state.attachments[attachment.category]
    local is_installed = installed ~= nil and installed.info.id == attachment.id
    draw_text(x, y, attachment.name .. " (" .. attachment.points .. " points)", is_installed and YELLOW or WHITE)
    draw_text(x, y + 10, state.kit.describe(attachment), GRAY)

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
    local level = item_level.get(gun)
    -- Guns have other categories than melee weapons.
    if selected ~= DAMAGE and state.kit.ATTACHMENTS[selected] == nil then
        selected = DAMAGE
    end
    local screen_w, screen_h = GuiGetScreenDimensions(gui)
    local width = math.min(WIDTH, screen_w - 16)
    local left, top = (screen_w - width) / 2, (screen_h - HEIGHT) / 2
    local right, bottom = left + width - 6, top + HEIGHT
    GuiZSetForNextWidget(gui, 10)
    GuiImageNinePiece(gui, new_id(), left, top, width, HEIGHT)

    draw_text(left + 6, top + 4, (EZWand(gun):GetName()), YELLOW)
    local used_slots = state.slots - #state.free_slots
    local has_parts = #state.kit.CATEGORIES > 0
    local summary = string.format("Slots %d/%d   Gold %d", used_slots, state.slots, get_money())
    if has_parts then
        summary = string.format("Points %d/%d   %s", state.points, state.kit.POINTS, summary)
    end
    draw_text_right(right, top + 4, summary, WHITE)

    draw_categories(state, level, left + 6, top + 22)

    local clicked, clicked_attachment
    if selected == DAMAGE then
        clicked = draw_damage(gun, state, level, left + LEFT_WIDTH, top + 22, right)
    end
    for i, attachment in ipairs(state.kit.ATTACHMENTS[selected] or {}) do
        local y = top + 22 + (i - 1) * ROW_HEIGHT
        local action = draw_attachment(state, attachment, left + LEFT_WIDTH, y, right)
        if action ~= nil then
            clicked, clicked_attachment = action, attachment
        end
    end

    local footer = has_parts and "Every part takes one slot. Removing it returns half of its price."
        or "Put spells into the free slots, every hit of the animal casts them."
    draw_text(left + 6, bottom - 13, footer, GRAY)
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
    update_reached_stage()
    local key = get_key()
    local gun, kit = get_held_gun()
    if gun ~= nil and not was_hint_shown[kit] then
        was_hint_shown[kit] = true
        local key_name = key == DEFAULT_KEY and "B" or "your weapon parts button"
        GamePrint("Press " .. key_name .. " to buy " .. kit.THING)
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
            GamePrint("Take a gun, a melee weapon, a horse or a druid staff into your hand to improve it")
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
    -- Clicks in the menu shouldn't shoot.
    fitting.block_shots(gun)
    draw(gun)
end

return gunsmith
