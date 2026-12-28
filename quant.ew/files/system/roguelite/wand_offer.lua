-- At the start of a run every player can pick one of several wands.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")

local offer = {}

-- Saved with the world, so the wands are still there after a restart.
local PENDING = "ew_roguelite_offer"

local BASE_CHOICES = 3
local MAX_WANDS = 4

-- What a wand is like depends on the place where it was created. rnd_wands makes them different for every player.
local SEED_X, SEED_Y = 7331, -4127

local CARD_WIDTH = 116
local CARD_GAP = 6
local TOP = 64
local ICONS = "data/ui_gfx/inventory/"
local SPELL_SIZE = 14

local gui = GuiCreate()

-- What is shown on the cards.
local cards
local is_folded = false

local function create_wand(i)
    local tier = 1 + (ctx.proxy_opt.roguelite_offer_tier or 0)
    local file = "data/entities/items/wand_level_0" .. tier .. ".xml"
    local wand = EZWand(file, SEED_X + i * 97, SEED_Y + i * 61)
    wands.improve(wand.entity_id)
    return wand
end

local function create_cards()
    cards = {}
    for i = 1, BASE_CHOICES + (ctx.proxy_opt.roguelite_offer_choices or 0) do
        local wand = create_wand(i)
        cards[i] = EZWand.Deserialize(wand:Serialize())
        EntityKill(wand.entity_id)
    end
end

function offer.start()
    GlobalsSetValue(PENDING, "1")
end

function offer.is_pending()
    return GlobalsGetValue(PENDING, "") == "1"
end

local function finish()
    GlobalsSetValue(PENDING, "")
    cards = nil
end

local function take(player, i)
    if #wands.get_all(player) >= MAX_WANDS then
        GamePrint("You can't carry more wands, drop one first")
        return
    end
    local wand = create_wand(i).entity_id
    local x, y = EntityGetTransform(player)
    EntitySetTransform(wand, x, y)
    local item = EntityGetFirstComponentIncludingDisabled(wand, "ItemComponent")
    if item ~= nil then
        ComponentSetValue2(item, "has_been_picked_by_player", true)
    end
    GamePickUpInventoryItem(player, wand, false)
    finish()
    CrossCall("ew_api_force_send_inventory")
end

local last_id

local function new_id()
    last_id = last_id + 1
    return last_id
end

local function draw_image(x, y, file, scale)
    GuiZSetForNextWidget(gui, 9)
    GuiImage(gui, new_id(), x, y, file, 1, scale, scale)
end

local function draw_text(x, y, text)
    GuiZSetForNextWidget(gui, 9)
    GuiText(gui, x, y, text)
end

local function draw_centered_button(center_x, y, text)
    local w = GuiGetTextDimensions(gui, text)
    GuiZSetForNextWidget(gui, 8)
    return GuiButton(gui, new_id(), center_x - w / 2, y, text)
end

local function get_stats(props)
    local seconds = function(frames)
        return string.format("%.2f s", frames / 60)
    end
    return {
        { "icon_gun_shuffle.png", GameTextGetTranslatedOrNot(props.shuffle and "$menu_yes" or "$menu_no") },
        { "icon_gun_actions_per_round.png", string.format("%.0f", props.spellsPerCast) },
        { "icon_fire_rate_wait.png", seconds(props.castDelay) },
        { "icon_gun_reload_time.png", seconds(props.rechargeTime) },
        { "icon_mana_max.png", string.format("%.0f", props.manaMax) },
        { "icon_mana_charge_speed.png", string.format("%.0f", props.manaChargeSpeed) },
        { "icon_gun_capacity.png", string.format("%.0f", props.capacity) },
        { "icon_spread_degrees.png", string.format("%.0f deg", props.spread) },
    }
end

local function get_spells(card)
    local spells = {}
    for _, list in ipairs({ card.always_cast_spells, card.spells }) do
        for _, spell in ipairs(list) do
            if spell ~= "" then
                table.insert(spells, spell)
            end
        end
    end
    return spells
end

-- Returns true if the wand should be taken.
local function draw_card(card, x, y, w, spell_rows)
    local h = 90 + spell_rows * SPELL_SIZE
    GuiZSetForNextWidget(gui, 10)
    GuiImageNinePiece(gui, new_id(), x, y, w, h)

    if card.sprite_image_file ~= "" then
        local sprite_w, sprite_h = GuiGetImageDimensions(gui, card.sprite_image_file, 2)
        draw_image(x + (w - sprite_w) / 2, y + 14 - sprite_h / 2, card.sprite_image_file, 2)
    end
    for i, stat in ipairs(get_stats(card.props)) do
        local stat_x = x + 5 + (i - 1) % 2 * w / 2
        local stat_y = y + 30 + math.floor((i - 1) / 2) * 11
        draw_image(stat_x, stat_y + 1, ICONS .. stat[1], 1)
        draw_text(stat_x + 11, stat_y, stat[2])
    end
    local per_row = math.floor((w - 8) / SPELL_SIZE)
    for i, spell in ipairs(get_spells(card)) do
        local info = spell_lookup[spell]
        local spell_x = x + 5 + (i - 1) % per_row * SPELL_SIZE
        local spell_y = y + 76 + math.floor((i - 1) / per_row) * SPELL_SIZE
        draw_image(spell_x, spell_y, info and info.icon or "data/ui_gfx/gun_actions/unidentified.png", 0.75)
    end
    return draw_centered_button(x + w / 2, y + h - 12, "[Take]")
end

-- `player` is nil if they can't take anything now.
function offer.update(player)
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    if not offer.is_pending() then
        return
    end
    if player == nil or ctx.is_inventory_open or ctx.is_texting then
        return
    end
    if cards == nil then
        create_cards()
    end
    last_id = 0
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)

    local screen_w = GuiGetScreenDimensions(gui)
    if is_folded then
        if draw_centered_button(screen_w / 2, TOP - 14, "[Choose a wand]") then
            is_folded = false
        end
        return
    end

    local n = #cards
    local w = math.min(CARD_WIDTH, (screen_w - 20 - (n - 1) * CARD_GAP) / n)
    local spell_rows = 1
    for _, card in ipairs(cards) do
        spell_rows = math.max(spell_rows, math.ceil(#get_spells(card) / math.floor((w - 8) / SPELL_SIZE)))
    end
    local title = "Choose a wand"
    draw_text((screen_w - GuiGetTextDimensions(gui, title)) / 2, TOP - 14, title)
    local left = (screen_w - n * w - (n - 1) * CARD_GAP) / 2
    for i, card in ipairs(cards) do
        if draw_card(card, left + (i - 1) * (w + CARD_GAP), TOP, w, spell_rows) then
            take(player, i)
            return
        end
    end
    local bottom = TOP + 90 + spell_rows * SPELL_SIZE + 6
    if draw_centered_button(screen_w / 2 - 50, bottom, "[Decide later]") then
        is_folded = true
    end
    if draw_centered_button(screen_w / 2 + 50, bottom, "[No, thanks]") then
        finish()
    end
end

return offer
