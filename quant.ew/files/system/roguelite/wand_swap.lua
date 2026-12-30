-- Players can only carry a few wands. Whoever takes another one from an offer chooses which one they drop for it.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")
local wand_offer = dofile_once("mods/quant.ew/files/system/roguelite/wand_offer.lua")

local wand_swap = {}

local cards
-- Which wands the cards are for.
local cards_key

-- Sprites with an animation can't be drawn in menus, only pictures.
local function get_image(file)
    if file == nil then
        return
    end
    -- All of ours have both files, in the same folder.
    if string.find(file, "^mods/quant%.ew/") then
        return (string.gsub(string.gsub(file, "_sprite%.xml$", ".png"), "%.xml$", ".png"))
    end
    return string.find(file, "%.png$") and file or nil
end

local function get_card(wand)
    local wrapped = EZWand(wand)
    local card = wand_offer.get_card(wrapped)
    card.image = get_image(card.image)
    card.button = "[Drop]"
    if fitting.get_core(wand) ~= nil then
        -- What it does is more useful than the numbers of a wand.
        card.title = wrapped:GetName()
        card.stats = nil
    end
    return card
end

local function update_cards(held)
    local key = table.concat(held, ",")
    if key ~= cards_key then
        cards_key = key
        cards = {}
        for i, wand in ipairs(held) do
            cards[i] = get_card(wand)
        end
    end
end

-- Has to be called on every frame until it returns something: "ready" if the player can take another wand, "back" if
-- they don't want to drop any of theirs.
function wand_swap.make_space(menu, player)
    local held = wands.get_all(player)
    if #held < wands.MAX then
        cards_key = nil
        return "ready"
    end
    update_cards(held)
    local picked = menu:draw("Which one do you drop for it?", cards, "[Back]")
    if picked == "skip" then
        cards_key = nil
        return "back"
    elseif picked ~= nil then
        cards_key = nil
        wands.drop(player, held[picked])
        return "ready"
    end
end

return wand_swap
