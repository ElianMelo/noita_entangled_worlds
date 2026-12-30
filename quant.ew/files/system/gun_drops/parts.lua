-- Everything a gun can be made of. Used by its spells (actions.lua, part_actions.lua), by the
-- drops (gun_drops.lua) and by the shop (gunsmith.lua).
--
-- Effects of elements and attachments only change shots of the gun, not other spells that are put into it:
--   damage, speed: percent of what the bullet has
--   delay: percent of the time between shots, less is faster
--   mana: percent of what the shot costs, less is cheaper
--   spread: degrees
--   crit: chance of a critical hit in percent
--   bullets: how many times more bullets are fired, 1 is twice as many. They use up as many more rounds
--   rounds: percent of what the magazine holds (see magazines.lua)

local dir = "mods/quant.ew/files/system/gun_drops/"

local parts = {}

-- Attachments of one gun can't be worth more points than this.
parts.POINTS = 100

-- For the texts of the shop.
parts.THING = "attachments and more damage for your gun"
-- The class that is good with them.
parts.CLASS = "gunner"

-- Effects of what has been drawn for the current shot, only used while a gun shoots.
parts.fitted = {}

-- Attachments and elements together can't make a gun faster than this, in percent. Otherwise all guns end up the same.
parts.MAX_FASTER = 35

-- Damage bonuses of the game's spells were made for wands that shoot slowly. Shots that are weaker than this only get
-- a part of them.
parts.FULL_BONUS_DAMAGE = 0.4

-- How each gun shoots, `damage` is for the first level (see core/item_level.lua). It has to be the same as in the file
-- of the projectile.
--   delay: frames between shots
--   magazine: how many rounds it has, and how many frames it takes to reload it. `manual` ones are only reloaded when
--             the player asks for it, `shells` are put in one by one, and each of them takes that long
--   mode: what makes it different from the others:
--     semi: one shot for every click
--     burst: this many shots in a row, then it waits for `pause` frames
--   lines: how that is described
parts.SHOTS = {
    {
        id = "EW_GUN_RIFLE",
        name = "Rifle shot",
        icon = "bullet",
        mana = 4,
        projectile = "rifle_bullet",
        count = 1,
        delay = 4,
        spread = 1,
        damage = 0.09,
        magazine = { rounds = 24, reload = 110 },
        mode = { burst = 3, pause = 22 },
        lines = { "Precise bursts of three" },
    },
    {
        id = "EW_GUN_SHOTGUN",
        name = "Shotgun shot",
        icon = "buckshot",
        mana = 14,
        projectile = "shotgun_pellet",
        count = 4,
        delay = 38,
        spread = 14,
        damage = 0.09,
        magazine = { rounds = 5, reload = 30, shells = true },
        mode = {},
        lines = { "Strong up close", "Loads shells one by one" },
    },
    {
        id = "EW_GUN_SNIPER",
        name = "Sniper shot",
        icon = "heavy_bullet",
        mana = 25,
        projectile = "sniper_bullet",
        count = 1,
        delay = 70,
        spread = 0,
        damage = 0.475,
        magazine = { rounds = 4, reload = 140 },
        mode = { semi = true },
        lines = { "One strong shot at a time" },
    },
    {
        id = "EW_GUN_PISTOL",
        name = "Pistol shot",
        icon = "light_bullet",
        mana = 4,
        projectile = "pistol_bullet",
        count = 1,
        delay = 9,
        spread = 1,
        damage = 0.1,
        magazine = { rounds = 12, reload = 50 },
        mode = { semi = true },
        lines = { "One shot for every click", "Reloads fast" },
    },
    {
        id = "EW_GUN_SMG",
        name = "SMG shot",
        icon = "smg_bullet",
        mana = 2,
        projectile = "smg_bullet",
        count = 1,
        delay = 4,
        spread = 7,
        damage = 0.0375,
        magazine = { rounds = 36, reload = 95 },
        mode = {},
        lines = { "Hold to spray, not precise" },
    },
    {
        id = "EW_GUN_REVOLVER",
        name = "Revolver shot",
        icon = "heavy_bullet",
        mana = 10,
        projectile = "revolver_bullet",
        count = 1,
        delay = 22,
        spread = 0,
        damage = 0.25,
        magazine = { rounds = 6, reload = 100, manual = true },
        mode = { semi = true },
        lines = { "One heavy shot for every click", "Only reloads when you tell it to" },
    },
}

parts.ELEMENTS = dofile_once(dir .. "elements.lua")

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
        {
            id = "IRON_SIGHTS",
            name = "Canted iron sights",
            points = 5,
            price = 80,
            effects = { crit = 3, spread = -2 },
        },
        { id = "RED_DOT", name = "Red dot sight", points = 15, price = 180, effects = { crit = 8 } },
        {
            id = "HOLOGRAPHIC",
            name = "Holographic sight",
            points = 25,
            price = 300,
            effects = { crit = 12, spread = -2 },
        },
        { id = "LPVO", name = "Low power scope", points = 30, price = 400, effects = { crit = 16, delay = 5 } },
        {
            id = "SCOPE",
            name = "Long range scope",
            points = 40,
            price = 600,
            effects = { crit = 30, speed = 15, delay = 20 },
        },
    },
    muzzle = {
        { id = "FLASH_HIDER", name = "Flash hider", points = 10, price = 140, effects = { crit = 4, spread = -2 } },
        { id = "COMPENSATOR", name = "Compensator", points = 20, price = 240, effects = { spread = -6, delay = 5 } },
        { id = "MUZZLE_BRAKE", name = "Muzzle brake", points = 25, price = 320, effects = { delay = -12, spread = 3 } },
        { id = "SUPPRESSOR", name = "Suppressor", points = 30, price = 400, effects = { crit = 20, speed = -15 } },
    },
    barrel = {
        {
            id = "SHORT_BARREL",
            name = "Short barrel",
            points = 20,
            price = 260,
            effects = { delay = -15, spread = 4, speed = -10 },
        },
        { id = "FLUTED_BARREL", name = "Fluted barrel", points = 15, price = 200, effects = { delay = -8 } },
        {
            id = "RIFLED_BARREL",
            name = "Rifled barrel",
            points = 20,
            price = 240,
            effects = { speed = 15, spread = -4 },
        },
        {
            id = "LONG_BARREL",
            name = "Long barrel",
            points = 30,
            price = 380,
            effects = { damage = 15, speed = 30, delay = 8 },
        },
        { id = "HEAVY_BARREL", name = "Heavy barrel", points = 35, price = 480, effects = { damage = 30, delay = 18 } },
    },
    underbarrel = {
        { id = "STUBBY_GRIP", name = "Stubby grip", points = 10, price = 120, effects = { delay = -4, spread = -1 } },
        { id = "VERTICAL_GRIP", name = "Vertical grip", points = 15, price = 180, effects = { spread = -5, crit = 2 } },
        { id = "ANGLED_GRIP", name = "Angled grip", points = 20, price = 240, effects = { delay = -6, spread = -2 } },
        {
            id = "BIPOD",
            name = "Bipod",
            points = 25,
            price = 320,
            effects = { spread = -14, crit = 6, delay = 5 },
        },
    },
    magazine = {
        {
            id = "EXTENDED_MAGAZINE",
            name = "Extended magazine",
            points = 25,
            price = 320,
            effects = { mana = -20, delay = 5, rounds = 50 },
        },
        {
            id = "DRUM_MAGAZINE",
            name = "Drum magazine",
            points = 40,
            price = 560,
            effects = { mana = -40, delay = 15, rounds = 100 },
        },
        {
            id = "TUNGSTEN_ROUNDS",
            name = "Tungsten-core rounds",
            points = 45,
            price = 640,
            effects = { damage = 40, speed = 10, mana = 25 },
        },
    },
    receiver = {
        {
            id = "FLASHLIGHT",
            name = "Flashlight",
            points = 5,
            price = 100,
            effects = {},
            text = "lights up what's in front of you",
            card = "flashlight",
        },
        {
            id = "FOLDING_STOCK",
            name = "Folding stock",
            points = 10,
            price = 140,
            effects = { delay = -6, spread = 1 },
        },
        {
            id = "LASER_SIGHT",
            name = "Laser sight",
            points = 15,
            price = 220,
            effects = { crit = 6, spread = -3 },
            card = "laser_sight",
        },
        { id = "HEAVY_STOCK", name = "Heavy stock", points = 15, price = 200, effects = { spread = -4, crit = 4 } },
        { id = "LIGHT_BOLT", name = "Light bolt", points = 20, price = 280, effects = { delay = -10, damage = -5 } },
        { id = "MATCH_TRIGGER", name = "Match trigger", points = 30, price = 440, effects = { delay = -15 } },
        {
            id = "BURST_SELECTOR",
            name = "Burst fire selector",
            points = 50,
            price = 800,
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
    { "bullets", "2x bullets and rounds" },
    { "rounds", "%+d%% rounds" },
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

-- How much elements and attachments that were drawn before the shot change it. Only used while a gun shoots.
function parts.total(effect)
    local sum = 0
    for _, effects in ipairs(parts.fitted) do
        sum = sum + (effects[effect] or 0)
    end
    return sum
end

-- `percent` is what everything that is in the gun adds up to.
function parts.get_delay_multiplier(percent)
    return 1 + math.max(-parts.MAX_FASTER, percent) / 100
end

-- Changes how long it takes until the next shot, `delay` is what it takes without anything. Other spells can't make it
-- faster than attachments can.
function parts.change_delay(delay)
    local multiplier = parts.get_delay_multiplier(parts.total("delay"))
    local min = math.floor(delay * (1 - parts.MAX_FASTER / 100) + 0.5)
    c.fire_rate_wait = math.max(min, math.floor(c.fire_rate_wait * multiplier + 0.5))
    current_reload_time = math.max(min, math.floor(current_reload_time * multiplier + 0.5))
end

-- Returns the spell of an element or attachment. It changes the shot after it. Used by part_actions.lua and spells of
-- classes, after the game's gun_actions.lua.
function parts.get_action(part, sprite)
    return {
        id = part.id,
        name = part.name,
        description = part.description or parts.describe(part),
        sprite = sprite,
        type = ACTION_TYPE_MODIFIER,
        spawn_level = "0",
        spawn_probability = "0",
        price = part.price or 100,
        mana = 0,
        custom_xml_file = part.card and dir .. part.card .. ".xml",
        action = function()
            if part.on_shot ~= nil then
                part.on_shot(c)
            end
            table.insert(parts.fitted, part.effects)
            draw_actions(1, true)
            table.remove(parts.fitted)
        end,
    }
end

-- Shots per second while the button is held, or clicked as fast as possible.
function parts.get_rate(shot)
    local burst = shot.mode.burst
    if burst ~= nil then
        return 60 * burst / (burst * shot.delay + shot.mode.pause)
    end
    return 60 / shot.delay
end

local function find(list, id)
    for _, part in ipairs(list) do
        if part.id == id then
            return part
        end
    end
end

function parts.get_shot(action_id)
    return find(parts.SHOTS, action_id)
end

function parts.get_element(action_id)
    return find(parts.ELEMENTS, action_id)
end

-- What a gun does is decided by its shot. Same as in classes/melee_parts.lua, fitting.lua works with both.
function parts.is_core(action_id)
    return parts.get_shot(action_id) ~= nil
end

function parts.get_damage(core_id)
    return parts.get_shot(core_id).damage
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
