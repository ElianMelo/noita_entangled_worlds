-- At the start of a run every player can pick one of three perks, once for every level of that upgrade.

local card_menu = dofile_once("mods/quant.ew/files/core/card_menu.lua")
local offer_queue = dofile_once("mods/quant.ew/files/core/offer_queue.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local info = dofile_once("mods/quant.ew/files/system/classes/info.lua")

local offer = {}

local CHOICES = 3

-- Useful for everyone, and without anything that could ruin the run.
local PERKS = {
    "BREATH_UNDERWATER",
    "CRITICAL_HIT",
    "FASTER_LEVITATION",
    "HOVER_BOOST",
    "IRON_STOMACH",
    "ITEM_RADAR",
    "LOW_HP_DAMAGE_BOOST",
    "LOW_RECOIL",
    "MOVEMENT_FASTER",
    "PROTECTION_ELECTRICITY",
    "PROTECTION_EXPLOSION",
    "PROTECTION_FIRE",
    "PROTECTION_MELEE",
    "PROTECTION_RADIOACTIVITY",
    "REPELLING_CAPE",
    "SAVING_GRACE",
    "SHIELD",
    "STAINLESS_ARMOUR",
    "STRONG_KICK",
    "WAND_RADAR",
}

local queue = offer_queue.new("ew_roguelite_perk_offer")
local menu = card_menu.new()

local offered, offered_number
local cards

-- Perks that were made for another class don't help.
local function is_for_other_class(perk)
    local class = ctx.proxy_opt.classes and GlobalsGetValue("ew_class", "") or ""
    if class == "" then
        return false
    end
    local is_for_other = false
    for id, perks in pairs(info.PERKS) do
        for _, other in ipairs(perks) do
            if other == perk then
                if id == class then
                    return false
                end
                is_for_other = true
            end
        end
    end
    return is_for_other
end

local function get_available()
    local banned = "," .. string.gsub(ctx.proxy_opt.perk_ban_list or "", "%s", "") .. ","
    local available = {}
    for _, perk in ipairs(PERKS) do
        if
            not string.find(banned, "," .. perk .. ",", 1, true)
            and get_perk_with_id(perk_list, perk) ~= nil
            and not GameHasFlagRun(get_perk_picked_flag_name(perk))
            and not is_for_other_class(perk)
        then
            table.insert(available, perk)
        end
    end
    return available
end

local function roll(number)
    local available = get_available()
    local seed_x, seed_y = stats.get_seed()
    SetRandomSeed(seed_x + 53 + number * 211, seed_y + 11)
    local perks = {}
    for _ = 1, math.min(CHOICES, #available) do
        table.insert(perks, table.remove(available, Random(1, #available)))
    end
    return perks
end

local function get_card(perk_id)
    local perk = get_perk_with_id(perk_list, perk_id)
    return {
        title = GameTextGetTranslatedOrNot(perk.ui_name),
        image = perk.ui_icon,
        lines = { GameTextGetTranslatedOrNot(perk.ui_description) },
        button = "[Take]",
    }
end

function offer.start(amount)
    for _ = 1, amount do
        queue:add()
    end
end

function offer.is_pending()
    return queue:get() ~= nil
end

-- `player` is nil if they can't take anything now.
function offer.update(player)
    menu:start_frame()
    local number = queue:get()
    if number == nil or player == nil or ctx.is_inventory_open or ctx.is_texting then
        return
    end
    dofile_once("data/scripts/perks/perk.lua")
    if offered_number ~= number then
        offered_number = number
        offered = roll(number)
        cards = {}
        for i, perk in ipairs(offered) do
            cards[i] = get_card(perk)
        end
    end
    if #offered == 0 then
        queue:remove()
        return
    end
    local picked = menu:draw("Choose a perk", cards, "[Discard all]")
    if picked == nil then
        return
    end
    queue:remove()
    if picked ~= "skip" then
        perk_pickup(nil, player, offered[picked], true, false, true)
    end
end

return offer
