-- Parts that can be put into melee weapons, like attachments of guns (gun_drops/parts.lua). part_kit.lua adds the
-- functions that the shop needs. Used by spells too, there can't be anything from the rest of the mod.
--
-- Effects, all of them are for the whole weapon:
--   damage, reach, knockback: percent
--   delay: percent of the time that attacks take, less is faster
--   stamina: percent of what attacks cost, less is better
--   crit: chance of a critical hit in percent
--   dig: how many pixels further it breaks blocks

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local part_kit = dofile_once(dir .. "part_kit.lua")

local melee_parts = {}

-- Parts of one weapon can't be worth more points than this.
melee_parts.POINTS = 100
-- For the texts of the shop.
melee_parts.THING = "parts and more damage for your weapon"
-- The class that is good with them.
melee_parts.CLASS = "warrior"

melee_parts.CATEGORIES = {
    { id = "blade", name = "Blade" },
    { id = "edge", name = "Edge" },
    { id = "guard", name = "Guard" },
    { id = "handle", name = "Handle" },
    { id = "pommel", name = "Pommel" },
    { id = "rune", name = "Rune" },
}

-- A weapon can only have one part of each category.
melee_parts.ATTACHMENTS = {
    blade = {
        { id = "LIGHT_BLADE", name = "Light blade", points = 15, price = 200, effects = { delay = -12, damage = -5 } },
        {
            id = "LONG_BLADE",
            name = "Long blade",
            points = 25,
            price = 340,
            effects = { reach = 18, delay = 5 },
        },
        {
            id = "HEAVY_BLADE",
            name = "Heavy blade",
            points = 30,
            price = 400,
            effects = { damage = 25, delay = 12, stamina = 10 },
        },
        {
            id = "SERRATED_BLADE",
            name = "Serrated blade",
            points = 25,
            price = 360,
            effects = { crit = 12 },
        },
        {
            id = "OBSIDIAN_BLADE",
            name = "Obsidian blade",
            points = 40,
            price = 600,
            effects = { damage = 18, crit = 10, stamina = 10 },
        },
    },
    edge = {
        { id = "SHARP_EDGE", name = "Sharpened edge", points = 15, price = 200, effects = { damage = 10 } },
        { id = "HOOKED_EDGE", name = "Hooked edge", points = 15, price = 180, effects = { crit = 6, knockback = -40 } },
        { id = "PICKAXE_EDGE", name = "Pickaxe teeth", points = 20, price = 280, effects = { dig = 4 } },
        { id = "DIAMOND_EDGE", name = "Diamond edge", points = 35, price = 520, effects = { damage = 18, dig = 2 } },
    },
    guard = {
        { id = "CROSS_GUARD", name = "Cross guard", points = 10, price = 140, effects = { knockback = 30 } },
        { id = "BASKET_GUARD", name = "Basket guard", points = 15, price = 220, effects = { stamina = -10 } },
        {
            id = "SPIKED_GUARD",
            name = "Spiked guard",
            points = 20,
            price = 280,
            effects = { damage = 6, knockback = 40 },
        },
    },
    handle = {
        { id = "LEATHER_GRIP", name = "Leather grip", points = 10, price = 120, effects = { stamina = -8 } },
        { id = "BALANCED_HANDLE", name = "Balanced handle", points = 20, price = 260, effects = { delay = -10 } },
        {
            id = "LONG_HANDLE",
            name = "Long handle",
            points = 20,
            price = 260,
            effects = { reach = 10, knockback = 15 },
        },
        {
            id = "FEATHER_HANDLE",
            name = "Feather handle",
            points = 30,
            price = 420,
            effects = { delay = -8, stamina = -15 },
        },
    },
    pommel = {
        { id = "COUNTERWEIGHT", name = "Counterweight", points = 15, price = 200, effects = { delay = -7 } },
        {
            id = "HEAVY_POMMEL",
            name = "Heavy pommel",
            points = 15,
            price = 200,
            effects = { damage = 8, knockback = 25 },
        },
        { id = "CRYSTAL_POMMEL", name = "Crystal pommel", points = 25, price = 340, effects = { crit = 9 } },
    },
    rune = {
        { id = "RUNE_STONE", name = "Rune of stone", points = 25, price = 400, effects = { dig = 5, knockback = 20 } },
        { id = "RUNE_ENDURANCE", name = "Rune of endurance", points = 30, price = 480, effects = { stamina = -25 } },
        { id = "RUNE_PRECISION", name = "Rune of precision", points = 35, price = 560, effects = { crit = 18 } },
        { id = "RUNE_FORCE", name = "Rune of force", points = 40, price = 640, effects = { damage = 28 } },
    },
}

function melee_parts.is_core(action_id)
    return info.is_melee_weapon(action_id)
end

function melee_parts.get_damage(core_id)
    return info.get_weapon(core_id).damage
end

return part_kit.finish(melee_parts, "EW_MELEE_PART_", dir .. "part_icons/", {
    { "damage", "%+d%% damage" },
    { "crit", "%+d%% crit chance" },
    { "delay", "attacks %d%% slower", "attacks %d%% faster" },
    { "reach", "%+d%% reach" },
    { "stamina", "%d%% more stamina used", "%d%% less stamina used" },
    { "dig", "breaks more blocks" },
    { "knockback", "%+d%% knockback" },
})
