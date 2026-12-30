-- Guns, melee weapons, horses, animals of druids and staffs have a level, and do more damage with every level. It's
-- saved in the weapon, so every game knows the level of everyone's weapons.
--
-- Weapons are about as weak as the wands of a new game at first, and don't get better by themselves. What is found
-- later has a somewhat higher level and more slots, but most of it has to be bought (gun_drops/gunsmith.lua): every
-- level also adds a slot. How far players have got decides how much they can buy. Staffs can't be improved, their level
-- is how far players had got when they found it.

local item_level = {}

local NAME = "ew_item_level"
local MAX = 10
-- How much more damage every level after the first one does, as a part of the damage of the first one.
item_level.GROWTH = 0.75
-- What the next level costs. The first one is for getting to level 2.
local PRICES = { 200, 350, 550, 850, 1200, 1700, 2300, 3000, 4000 }
-- One slot is for the element and one for what the weapon does, the others are for parts and spells.
local MIN_SLOTS = 3
item_level.MAX_SLOTS = 8
-- Chance in percent that a weapon that is found has no element, by its tier. Later ones have one nearly always.
local PLAIN_CHANCE = { 60, 40, 20 }

local function get_var(item)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(item, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == NAME then
            return var
        end
    end
end

function item_level.clamp(level)
    return math.max(1, math.min(MAX, math.floor(level)))
end

function item_level.set(item, level)
    local var = get_var(item) or EntityAddComponent2(item, "VariableStorageComponent", { name = NAME })
    ComponentSetValue2(var, "value_int", item_level.clamp(level))
end

-- Things without a level are like the first one.
function item_level.get(item)
    local var = item ~= nil and item ~= 0 and EntityGetIsAlive(item) and get_var(item)
    return var and item_level.clamp(ComponentGetValue2(var, "value_int")) or 1
end

-- `growth` is only for things that aren't weapons.
function item_level.get_multiplier(level, growth)
    return 1 + (growth or item_level.GROWTH) * (item_level.clamp(level) - 1)
end

-- Level of weapons that are found, `tier` is 1 in the first level and 1 more for every holy mountain after it.
function item_level.get_found(tier)
    return item_level.clamp(1 + (tier - 1) / 2)
end

-- How many slots weapons have when they are found.
function item_level.get_slots(tier)
    return math.min(item_level.MAX_SLOTS, MIN_SLOTS - 1 + tier)
end

-- Returns one of the elements that are possible for the weapon, or nil. Needs SetRandomSeed before.
function item_level.roll_element(possible, tier)
    if Random(1, 100) <= (PLAIN_CHANCE[tier] or 0) then
        return nil
    end
    return possible[Random(0, #possible)]
end

-- The highest one that can be bought, `stage` is how many holy mountains the player has left behind.
function item_level.get_limit(stage)
    return item_level.clamp(stage + 2)
end

-- Returns nil if there is no better level.
function item_level.get_price(level)
    return PRICES[item_level.clamp(level)]
end

return item_level
