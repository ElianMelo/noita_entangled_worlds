-- What classes are offered: melee weapons, wands, guns and staffs. All of them are wands for the game, so they are
-- synced and saved like any other wand.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local elements = dofile_once("mods/quant.ew/files/system/gun_drops/elements.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local gun_drops = dofile_once("mods/quant.ew/files/system/gun_drops/gun_drops.lua")
local wand_offer = dofile_once("mods/quant.ew/files/system/roguelite/wand_offer.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")

local items = {}

local MIN_SLOTS = 3
local MAX_SLOTS = 8
local MAGE_SPELLS = 2
-- Damage in the game's files is this much smaller than what players see.
local HP = 25

local function pick(list, amount)
    local left = {}
    for _, item in ipairs(list) do
        table.insert(left, item)
    end
    local picked = {}
    while #left > 0 and #picked < amount do
        table.insert(picked, table.remove(left, Random(1, #left)))
    end
    return picked
end

local function get_slots(tier)
    return math.min(MAX_SLOTS, MIN_SLOTS + math.floor(tier / 2))
end

local function per_second(frames)
    return string.format("%.1f per second", 60 / frames)
end

-- `slots` includes the last one, which is for what the weapon does. The first one is for the element, if it has one.
local function create_weapon(name, image, grip, tip_x, action, slots, props, x, y, element)
    -- Dropped guns are empty wands too.
    local wand = EZWand(EntityLoad("mods/quant.ew/files/system/gun_drops/gun.xml", x, y))
    wand:SetProperties(props)
    wand.capacity = slots
    if element ~= nil then
        fitting.add_card(wand.entity_id, element.id, 0)
    end
    fitting.add_card(wand.entity_id, action, slots - 1)
    wand:SetSprite(image, grip[1], grip[2], tip_x, 0)
    wand:SetName(name, true)
    return wand.entity_id
end

local function get_melee_weapon(weapon, element, tier)
    local delay = math.max(4, math.floor(weapon.delay * 0.95 ^ (tier - 1) + 0.5))
    if element ~= nil then
        delay = math.max(4, math.floor(delay * (1 + (element.effects.delay or 0) / 100) + 0.5))
    end
    local slots = get_slots(tier)
    local prefix = element and element.gun_name or "Steel"
    local name = prefix .. " " .. weapon.name
    local damage = weapon.damage * (1 + (element and element.effects.damage or 0) / 100)
    local lines = {
        string.format("Damage: %.0f", damage * HP),
        "Reach: " .. weapon.reach,
    }
    -- The others take as long as the player wants.
    if not weapon.single then
        table.insert(lines, "Speed: " .. per_second(delay))
    end
    for _, line in ipairs(weapon.lines) do
        table.insert(lines, line)
    end
    table.insert(lines, element and element.description or "No element")
    return {
        card = {
            title = name,
            image = info.get_image(weapon.file, element),
            lines = lines,
            button = "[Take]",
        },
        create = function(x, y)
            -- The mana is only for spells that are put into the free slots.
            local props = {
                manaMax = 80 + 40 * tier,
                mana = 80 + 40 * tier,
                manaChargeSpeed = 30 + 15 * tier,
                castDelay = delay,
                rechargeTime = delay,
            }
            local image = info.get_image(weapon.file, element)
            local tip = weapon.picture_length
            return create_weapon(name, image, weapon.grip, tip, weapon.id, slots, props, x, y, element)
        end,
    }
end

local function get_staff(summon, tier)
    local slots = get_slots(tier)
    local mana = 160 + 40 * tier
    return {
        card = {
            title = summon.name,
            image = dir .. "staff_" .. summon.file .. ".png",
            lines = {
                summon.creature,
                summon.text,
                "Up to " .. math.floor(info.SUMMON_POINTS / summon.points) .. " at once",
                string.format("Mana: %d of %d", summon.mana, mana),
                "Free slots: " .. slots - 1,
            },
            button = "[Take]",
        },
        create = function(x, y)
            local props = {
                manaMax = mana,
                mana = mana,
                manaChargeSpeed = 16 + 6 * tier,
                castDelay = 30,
                rechargeTime = 40,
            }
            local image = dir .. "staff_" .. summon.file .. "_sprite.xml"
            return create_weapon(summon.name, image, { 7, 3 }, 15, summon.id, slots, props, x, y)
        end,
    }
end

local function get_gun(gun, tier)
    local custom = gun_drops.roll_custom()
    custom.slots = math.min(MAX_SLOTS, math.max(custom.slots, get_slots(tier)))
    local card = gun_drops.get_card(gun, custom)
    card.button = "[Take]"
    return {
        card = card,
        create = function(x, y)
            return gun_drops.spawn_gun(gun, x, y, custom)
        end,
    }
end

local function get_spells(tier, number, i)
    -- For the type of the spells. They are the same whenever this is called.
    dofile_once("data/scripts/gun/gun_enums.lua")
    local seed_x, seed_y = stats.get_seed()
    local spells = {}
    for n = 1, MAGE_SPELLS do
        local x, y = seed_x + number * 331 + i * 47, seed_y + n * 53
        local kind = n == 1 and ACTION_TYPE_PROJECTILE or ACTION_TYPE_MODIFIER
        table.insert(spells, GetRandomActionWithType(x, y, tier, kind, n))
    end
    return spells
end

local function get_wand(tier, number, i)
    -- One better than what others would get.
    local wand = wand_offer.create_wand(tier + 1, number, i)
    local card = wand_offer.get_card(wand)
    EntityKill(wand.entity_id)
    local spells = get_spells(math.min(6, tier + 1), number, i)
    card.lines = { "And two spells:" }
    card.extra_icons = {}
    for _, spell in ipairs(spells) do
        table.insert(card.extra_icons, wand_offer.get_spell_icon(spell))
    end
    return {
        card = card,
        spells = spells,
        create = function()
            return wand_offer.create_wand(tier + 1, number, i).entity_id
        end,
    }
end

-- Returns what can be picked, it's always the same for the same offer. All of it has a `card` for the menu and a
-- function to `create` it, some also have `spells` that belong to it.
function items.roll(class, number, stage)
    local tier = 1 + (ctx.proxy_opt.roguelite_offer_tier or 0) + stage
    local choices = wand_offer.get_choices()
    local result = {}
    if class == "mage" then
        for i = 1, choices do
            table.insert(result, get_wand(tier, number, i))
        end
        return result
    end

    local seed_x, seed_y = stats.get_seed()
    SetRandomSeed(seed_x + number * 577, seed_y + number * 31)
    if class == "warrior" then
        for _, weapon in ipairs(pick(info.WEAPONS, choices)) do
            -- Steel is as likely as every element.
            local element = elements[Random(0, #elements)]
            table.insert(result, get_melee_weapon(weapon, element, tier))
        end
    elseif class == "summoner" then
        for _, summon in ipairs(pick(info.SUMMONS, choices)) do
            table.insert(result, get_staff(summon, tier))
        end
    else
        for _, gun in ipairs(pick(gun_drops.get_all_guns(), choices)) do
            table.insert(result, get_gun(gun, tier))
        end
    end
    return result
end

return items
