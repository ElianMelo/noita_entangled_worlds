-- Everything a gun can be made of. Used by its spells (actions.lua, part_actions.lua), by the
-- drops (gun_drops.lua) and by the shop (gunsmith.lua).
--
-- Effects of elements and attachments only change shots of the gun, not other spells that are put into it:
--   damage, speed: percent of what the bullet has
--   delay: percent of the time between shots, less is faster
--   mana: percent of what the shot costs, less is cheaper
--   spread: degrees
--   crit: chance of a critical hit in percent
--   bullets: how many times more bullets are fired, 1 is twice as many

local dir = "mods/quant.ew/files/system/gun_drops/"

local parts = {}

-- Attachments of one gun can't be worth more points than this.
parts.POINTS = 100

-- Effects of what has been drawn for the current shot, only used while a gun shoots.
parts.fitted = {}

parts.SHOTS = {
    {
        id = "EW_GUN_RIFLE",
        name = "Rifle shot",
        icon = "bullet",
        mana = 8,
        projectile = "rifle_bullet",
        count = 1,
        spread = 2,
        damage = 0.15,
    },
    {
        id = "EW_GUN_SHOTGUN",
        name = "Shotgun shot",
        icon = "buckshot",
        mana = 30,
        projectile = "shotgun_pellet",
        count = 4,
        spread = 14,
        damage = 0.27,
    },
    {
        id = "EW_GUN_SNIPER",
        name = "Sniper shot",
        icon = "heavy_bullet",
        mana = 60,
        projectile = "sniper_bullet",
        count = 1,
        spread = 0,
        damage = 1,
    },
}

-- `on_shot` gets the state of the shot, it's the same as `c` in gun_actions.lua.
parts.ELEMENTS = {
    {
        id = "EW_GUN_POISON",
        name = "Poison rounds",
        description = "Poisons whoever is hit",
        gun_name = "Toxic",
        icon = "poison_trail",
        effects = { mana = 20 },
        on_shot = function(shot)
            shot.game_effect_entities = shot.game_effect_entities .. "data/entities/misc/effect_apply_poison.xml,"
            shot.extra_entities = shot.extra_entities .. "data/entities/particles/tinyspark_green.xml,"
        end,
    },
    {
        id = "EW_GUN_FIRE",
        name = "Fire rounds",
        description = "Sets whoever is hit on fire",
        gun_name = "Incendiary",
        icon = "burn_trail",
        effects = { mana = 20 },
        on_shot = function(shot)
            shot.game_effect_entities = shot.game_effect_entities .. "data/entities/misc/effect_apply_on_fire.xml,"
            shot.extra_entities = shot.extra_entities .. dir .. "fire_trail.xml,"
        end,
    },
    {
        id = "EW_GUN_ICE",
        name = "Ice rounds",
        description = "Freezes whoever is hit",
        gun_name = "Frost",
        icon = "freeze",
        effects = { mana = 30 },
        on_shot = function(shot)
            shot.damage_ice_add = shot.damage_ice_add + 0.1
            shot.game_effect_entities = shot.game_effect_entities .. "data/entities/misc/effect_frozen.xml,"
            shot.extra_entities = shot.extra_entities .. "data/entities/particles/freeze_charge.xml,"
        end,
    },
    {
        id = "EW_GUN_EXPLOSIVE",
        name = "Explosive rounds",
        description = "Bullets explode when they hit something",
        gun_name = "Explosive",
        icon = "explosive_projectile",
        effects = { mana = 50, delay = 20 },
        on_shot = function(shot)
            shot.explosion_radius = shot.explosion_radius + 8
            shot.damage_explosion_add = shot.damage_explosion_add + 0.1
        end,
    },
}

parts.CATEGORIES = {
    { id = "optic", name = "Optics" },
    { id = "muzzle", name = "Muzzle" },
    { id = "barrel", name = "Barrel" },
    { id = "underbarrel", name = "Underbarrel" },
    { id = "magazine", name = "Magazine and ammo" },
    { id = "receiver", name = "Receiver" },
}

-- A gun can only have one attachment of each category.
-- `card` is for those that do something while the gun is held, not only when it shoots.
parts.ATTACHMENTS = {
    optic = {
        { id = "IRON_SIGHTS", name = "Canted iron sights", points = 5, price = 40, effects = { crit = 3, spread = -2 } },
        { id = "RED_DOT", name = "Red dot sight", points = 15, price = 90, effects = { crit = 8 } },
        { id = "HOLOGRAPHIC", name = "Holographic sight", points = 25, price = 150, effects = { crit = 12, spread = -2 } },
        { id = "LPVO", name = "Low power scope", points = 30, price = 200, effects = { crit = 16, delay = 5 } },
        {
            id = "SCOPE",
            name = "Long range scope",
            points = 40,
            price = 300,
            effects = { crit = 30, speed = 15, delay = 20 },
        },
    },
    muzzle = {
        { id = "FLASH_HIDER", name = "Flash hider", points = 10, price = 70, effects = { crit = 4, spread = -2 } },
        { id = "COMPENSATOR", name = "Compensator", points = 20, price = 120, effects = { spread = -6, delay = 5 } },
        { id = "MUZZLE_BRAKE", name = "Muzzle brake", points = 25, price = 160, effects = { delay = -12, spread = 3 } },
        { id = "SUPPRESSOR", name = "Suppressor", points = 30, price = 200, effects = { crit = 20, speed = -15 } },
    },
    barrel = {
        {
            id = "SHORT_BARREL",
            name = "Short barrel",
            points = 20,
            price = 130,
            effects = { delay = -15, spread = 4, speed = -10 },
        },
        { id = "FLUTED_BARREL", name = "Fluted barrel", points = 15, price = 100, effects = { delay = -8 } },
        { id = "RIFLED_BARREL", name = "Rifled barrel", points = 20, price = 120, effects = { speed = 15, spread = -4 } },
        {
            id = "LONG_BARREL",
            name = "Long barrel",
            points = 30,
            price = 190,
            effects = { damage = 15, speed = 30, delay = 8 },
        },
        { id = "HEAVY_BARREL", name = "Heavy barrel", points = 35, price = 240, effects = { damage = 30, delay = 18 } },
    },
    underbarrel = {
        { id = "STUBBY_GRIP", name = "Stubby grip", points = 10, price = 60, effects = { delay = -4, spread = -1 } },
        { id = "VERTICAL_GRIP", name = "Vertical grip", points = 15, price = 90, effects = { spread = -5, crit = 2 } },
        { id = "ANGLED_GRIP", name = "Angled grip", points = 20, price = 120, effects = { delay = -6, spread = -2 } },
        {
            id = "BIPOD",
            name = "Bipod",
            points = 25,
            price = 160,
            effects = { spread = -14, crit = 6, delay = 5 },
        },
    },
    magazine = {
        {
            id = "EXTENDED_MAGAZINE",
            name = "Extended magazine",
            points = 25,
            price = 160,
            effects = { mana = -20, delay = 5 },
        },
        { id = "DRUM_MAGAZINE", name = "Drum magazine", points = 40, price = 280, effects = { mana = -40, delay = 15 } },
        {
            id = "TUNGSTEN_ROUNDS",
            name = "Tungsten-core rounds",
            points = 45,
            price = 320,
            effects = { damage = 40, speed = 10, mana = 25 },
        },
    },
    receiver = {
        {
            id = "FLASHLIGHT",
            name = "Flashlight",
            points = 5,
            price = 50,
            effects = {},
            text = "lights up what's in front of you",
            card = "flashlight",
        },
        { id = "FOLDING_STOCK", name = "Folding stock", points = 10, price = 70, effects = { delay = -6, spread = 1 } },
        {
            id = "LASER_SIGHT",
            name = "Laser sight",
            points = 15,
            price = 110,
            effects = { crit = 6, spread = -3 },
            card = "laser_sight",
        },
        { id = "HEAVY_STOCK", name = "Heavy stock", points = 15, price = 100, effects = { spread = -4, crit = 4 } },
        { id = "LIGHT_BOLT", name = "Light bolt", points = 20, price = 140, effects = { delay = -10, damage = -5 } },
        { id = "MATCH_TRIGGER", name = "Match trigger", points = 30, price = 220, effects = { delay = -15 } },
        {
            id = "BURST_SELECTOR",
            name = "Burst fire selector",
            points = 50,
            price = 400,
            effects = { bullets = 1, mana = 60, delay = 25, spread = 3 },
        },
    },
}

for category, attachments in pairs(parts.ATTACHMENTS) do
    for _, attachment in ipairs(attachments) do
        attachment.category = category
        attachment.icon = dir .. "icons/" .. string.lower(attachment.id) .. ".png"
        -- Has to be different from ids of other spells.
        attachment.id = "EW_GUN_" .. attachment.id
    end
end

-- Most important first, that's how they are shown.
local TEXTS = {
    { "bullets", "2x bullets" },
    { "damage", "%+d%% damage" },
    { "crit", "%+d%% crit chance" },
    { "delay", "fires %d%% slower", "fires %d%% faster" },
    { "mana", "%d%% more mana", "%d%% less mana" },
    { "speed", "%+d%% bullet speed" },
    { "spread", "%+d deg spread" },
}

function parts.describe(part)
    local texts = {}
    for _, text in ipairs(TEXTS) do
        local value = part.effects[text[1]]
        if value ~= nil then
            if text[3] ~= nil then
                table.insert(texts, string.format(value > 0 and text[2] or text[3], math.abs(value)))
            else
                table.insert(texts, string.format(text[2], value))
            end
        end
    end
    if part.text ~= nil then
        table.insert(texts, part.text)
    end
    return table.concat(texts, ", ")
end

local function find(list, id)
    for _, part in ipairs(list) do
        if part.id == id then
            return part
        end
    end
end

function parts.is_shot(action_id)
    return find(parts.SHOTS, action_id) ~= nil
end

function parts.get_attachment(action_id)
    for _, attachments in pairs(parts.ATTACHMENTS) do
        local attachment = find(attachments, action_id)
        if attachment ~= nil then
            return attachment
        end
    end
end

return parts
