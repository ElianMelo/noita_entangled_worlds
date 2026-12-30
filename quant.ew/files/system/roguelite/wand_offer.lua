-- At the start of a run every player can pick one of several wands. Bosses of the arenas give them too.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local card_menu = dofile_once("mods/quant.ew/files/core/card_menu.lua")
local offer_queue = dofile_once("mods/quant.ew/files/core/offer_queue.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")

local offer = {}

local BASE_CHOICES = 3
local MAX_TIER = 6

-- What a wand is like depends on the place where it was created. rnd_wands makes them different for every player.
local SEED_X, SEED_Y = 7331, -4127

local ICONS = "data/ui_gfx/inventory/"

local queue = offer_queue.new("ew_roguelite_offer")
local menu = card_menu.new()

local cards
local cards_number
-- Number of the card that was picked, while the player decides which wand they drop for it.
local picked

function offer.get_choices()
    return BASE_CHOICES + (ctx.proxy_opt.roguelite_offer_choices or 0)
end

-- `i` is the number of the card and `number` the one of the offer.
function offer.create_wand(tier, number, i)
    local file = "data/entities/items/wand_level_0" .. math.min(MAX_TIER, tier) .. ".xml"
    local wand = EZWand(file, SEED_X + i * 97 + (number - 1) * 1013, SEED_Y + i * 61)
    wands.improve(wand.entity_id)
    return wand
end

local function get_stats(props)
    local seconds = function(frames)
        return string.format("%.2f s", frames / 60)
    end
    return {
        { ICONS .. "icon_gun_shuffle.png", GameTextGetTranslatedOrNot(props.shuffle and "$menu_yes" or "$menu_no") },
        { ICONS .. "icon_gun_actions_per_round.png", string.format("%.0f", props.spellsPerCast) },
        { ICONS .. "icon_fire_rate_wait.png", seconds(props.castDelay) },
        { ICONS .. "icon_gun_reload_time.png", seconds(props.rechargeTime) },
        { ICONS .. "icon_mana_max.png", string.format("%.0f", props.manaMax) },
        { ICONS .. "icon_mana_charge_speed.png", string.format("%.0f", props.manaChargeSpeed) },
        { ICONS .. "icon_gun_capacity.png", string.format("%.0f", props.capacity) },
        { ICONS .. "icon_spread_degrees.png", string.format("%.0f deg", props.spread) },
    }
end

function offer.get_spell_icon(spell)
    local info = spell_lookup[spell]
    return info and info.icon or "data/ui_gfx/gun_actions/unidentified.png"
end

-- See card_menu.lua for what is in it.
function offer.get_card(wand)
    local info = EZWand.Deserialize(wand:Serialize())
    local icons = {}
    for _, list in ipairs({ info.always_cast_spells, info.spells }) do
        for _, spell in ipairs(list) do
            if spell ~= "" then
                table.insert(icons, offer.get_spell_icon(spell))
            end
        end
    end
    return {
        image = info.sprite_image_file ~= "" and info.sprite_image_file or nil,
        stats = get_stats(info.props),
        icons = icons,
        button = "[Take]",
    }
end

-- `stage` is how many levels are done already. One level of "Finer Wands" from the upgrade tree counts at the start of a
-- run, and one more after every level. Otherwise a run started with weapons from far below, which nothing in the first
-- level is made for.
function offer.get_tier(stage)
    return 1 + stage + math.min(ctx.proxy_opt.roguelite_offer_tier or 0, stage + 1)
end

-- `stage` is how many levels are done already.
function offer.start(stage)
    queue:add(stage or 0)
end

function offer.is_pending()
    return queue:get() ~= nil
end

-- `player` is nil if they can't take anything now.
function offer.update(player)
    menu:start_frame()
    local number, stage = queue:get()
    if number == nil or player == nil or ctx.is_inventory_open or ctx.is_texting then
        return
    end
    if cards_number ~= number then
        cards_number = number
        picked = nil
        cards = {}
        for i = 1, offer.get_choices() do
            local wand = offer.create_wand(offer.get_tier(stage), number, i)
            cards[i] = offer.get_card(wand)
            EntityKill(wand.entity_id)
        end
    end
    if picked == nil then
        picked = menu:draw("Choose a wand", cards, true)
        if picked == "skip" then
            picked = nil
            queue:remove()
        end
        return
    end
    local wand_swap = dofile_once("mods/quant.ew/files/system/roguelite/wand_swap.lua")
    local result = wand_swap.make_space(menu, player)
    if result == "ready" then
        wands.give(player, offer.create_wand(offer.get_tier(stage), number, picked).entity_id)
        queue:remove()
    end
    if result ~= nil then
        picked = nil
    end
end

return offer
