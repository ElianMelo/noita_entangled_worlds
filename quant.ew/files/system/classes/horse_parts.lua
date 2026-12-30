-- Parts that can be put on horses, like the ones of melee weapons (melee_parts.lua).
--
-- Effects, all of them are for the horse as a whole. The ones of melee weapons do the same here, but `reach` is how far
-- its attack gets and `delay` how long it takes until the next one. Others:
--   trample: percent of the damage when it only runs over enemies
--   speed, jump: percent of how fast it runs and how high it jumps

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local part_kit = dofile_once(dir .. "part_kit.lua")

local horse_parts = {}

-- Parts of one horse can't be worth more points than this.
horse_parts.POINTS = 100
-- For the texts of the shop.
horse_parts.THING = "parts and more damage for your horse"
-- The class that is good with them.
horse_parts.CLASS = "tamer"

horse_parts.CATEGORIES = {
    { id = "horseshoes", name = "Horseshoes" },
    { id = "saddle", name = "Saddle" },
    { id = "bridle", name = "Bridle" },
    { id = "barding", name = "Barding" },
    { id = "mane", name = "Mane" },
    { id = "charm", name = "Charm" },
}

-- A horse can only have one part of each category.
horse_parts.ATTACHMENTS = {
    horseshoes = {
        { id = "IRON_SHOES", name = "Iron horseshoes", points = 10, price = 140, effects = { damage = 8 } },
        {
            id = "LIGHT_SHOES",
            name = "Light horseshoes",
            points = 20,
            price = 260,
            effects = { speed = 10, delay = -6 },
        },
        {
            id = "SPIKED_SHOES",
            name = "Spiked horseshoes",
            points = 25,
            price = 340,
            effects = { damage = 10, trample = 40 },
        },
        {
            id = "DIAMOND_SHOES",
            name = "Diamond horseshoes",
            points = 35,
            price = 520,
            effects = { damage = 15, dig = 3 },
        },
    },
    saddle = {
        {
            id = "COMFORTABLE_SADDLE",
            name = "Comfortable saddle",
            points = 15,
            price = 200,
            effects = { stamina = -15 },
        },
        {
            id = "RACING_SADDLE",
            name = "Racing saddle",
            points = 20,
            price = 280,
            effects = { speed = 14, damage = -5 },
        },
        { id = "WAR_SADDLE", name = "War saddle", points = 25, price = 360, effects = { damage = 12, stamina = -8 } },
    },
    bridle = {
        { id = "LEATHER_BRIDLE", name = "Leather bridle", points = 10, price = 120, effects = { delay = -8 } },
        { id = "SPURS", name = "Spurs", points = 25, price = 340, effects = { reach = 22, stamina = 8 } },
        { id = "SILVER_BRIDLE", name = "Silver bridle", points = 25, price = 360, effects = { crit = 11 } },
    },
    barding = {
        {
            id = "LEATHER_BARDING",
            name = "Leather barding",
            points = 15,
            price = 200,
            effects = { damage = 5, knockback = 30 },
        },
        {
            id = "STEEL_BARDING",
            name = "Steel barding",
            points = 35,
            price = 480,
            effects = { damage = 26, knockback = 40, speed = -8 },
        },
        {
            id = "SPIKED_BARDING",
            name = "Spiked barding",
            points = 40,
            price = 600,
            effects = { damage = 14, trample = 60 },
        },
    },
    mane = {
        { id = "BRAIDED_MANE", name = "Braided mane", points = 10, price = 140, effects = { crit = 5 } },
        { id = "WIND_RIBBONS", name = "Wind ribbons", points = 20, price = 280, effects = { speed = 8, jump = 12 } },
        {
            id = "BATTLE_BANNER",
            name = "Battle banner",
            points = 25,
            price = 360,
            effects = { crit = 13, stamina = 5 },
        },
    },
    charm = {
        { id = "CHARM_ENDURANCE", name = "Charm of endurance", points = 30, price = 480, effects = { stamina = -25 } },
        { id = "CHARM_WINGS", name = "Charm of wings", points = 35, price = 520, effects = { jump = 25, reach = 10 } },
        { id = "CHARM_LUCK", name = "Charm of luck", points = 35, price = 560, effects = { crit = 18 } },
        { id = "CHARM_FORCE", name = "Charm of force", points = 40, price = 640, effects = { damage = 28 } },
    },
}

function horse_parts.is_core(action_id)
    return info.get_horse(action_id) ~= nil
end

function horse_parts.get_damage(core_id)
    return info.get_weapon(core_id).damage
end

return part_kit.finish(horse_parts, "EW_HORSE_PART_", dir .. "horses/part_icons/", {
    { "damage", "%+d%% damage" },
    { "trample", "%+d%% trample damage" },
    { "crit", "%+d%% crit chance" },
    { "delay", "attacks %d%% slower", "attacks %d%% faster" },
    { "reach", "%+d%% attack distance" },
    { "speed", "%+d%% speed" },
    { "jump", "%+d%% jump height" },
    { "stamina", "%d%% more stamina used", "%d%% less stamina used" },
    { "dig", "breaks more blocks" },
    { "knockback", "%+d%% knockback" },
})
