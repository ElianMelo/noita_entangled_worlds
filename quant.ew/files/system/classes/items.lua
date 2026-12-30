-- What classes are offered: melee weapons, wands, guns, staffs, horses and animals. All of them are wands for the game,
-- so they are synced and saved like any other wand.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local elements = dofile_once("mods/quant.ew/files/system/gun_drops/elements.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local gun_parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")
local gun_drops = dofile_once("mods/quant.ew/files/system/gun_drops/gun_drops.lua")
local wand_offer = dofile_once("mods/quant.ew/files/system/roguelite/wand_offer.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")

local druid = dofile_once(dir .. "druid.lua")

local items = {}

local MIN_SLOTS = 3
local MIN_MELEE_SLOTS = 4
local MAX_SLOTS = 8
local MAGE_SPELLS = 2
-- Otherwise mages find a spell.
local MAGE_WAND_CHANCE = 50
-- Damage in the game's files is this much smaller than what players see.
local HP = 25
local ON_HIT_TEXT = "Every hit casts other spells in it"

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

local function get_slots(tier, min)
    return math.min(MAX_SLOTS, (min or MIN_SLOTS) + math.floor(tier / 2))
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

-- Same for melee weapons, horses and animals. The mana is only for spells that are put into the free slots.
local function get_props(tier, delay)
    return {
        manaMax = 80 + 40 * tier,
        mana = 80 + 40 * tier,
        manaChargeSpeed = 30 + 15 * tier,
        castDelay = delay,
        rechargeTime = delay,
    }
end

-- Parts change it when the weapon is used, see actions.lua.
local function get_delay(weapon, element)
    return math.max(4, math.floor(weapon.delay * (1 + (element and element.effects.delay or 0) / 100) + 0.5))
end

local function get_damage_text(weapon, element, level)
    local damage = weapon.damage * (1 + (element and element.effects.damage or 0) / 100)
    return string.format("Damage: %.1f", damage * item_level.get_multiplier(level) * HP)
end

local function get_stamina_text(weapon)
    if weapon.attack == "flail" or weapon.attack == "yoyo" then
        return string.format("Stamina: %.0f per second", weapon.stamina * 60)
    end
    return string.format("Stamina: %.0f", weapon.stamina)
end

local function get_name(thing, element, level, without_element)
    return (element and element.gun_name or without_element) .. " " .. thing.name .. " Lv." .. level
end

-- `tier` is how far players have got, it decides how many slots and how much mana there is.
local function get_melee_weapon(weapon, element, tier)
    local delay = get_delay(weapon, element)
    local slots = get_slots(tier, MIN_MELEE_SLOTS)
    local level = item_level.get_found(tier)
    local name = get_name(weapon, element, level, "Steel")
    local lines = { get_damage_text(weapon, element, level), "Reach: " .. weapon.reach }
    -- The others take as long as the player wants.
    if not weapon.single then
        table.insert(lines, "Speed: " .. per_second(delay))
    end
    table.insert(lines, get_stamina_text(weapon))
    for _, line in ipairs(weapon.lines) do
        table.insert(lines, line)
    end
    table.insert(lines, element and element.description or "No element")
    table.insert(lines, "Slots: " .. slots)
    table.insert(lines, ON_HIT_TEXT)
    return {
        card = {
            title = name,
            image = info.get_image(weapon.file, element),
            lines = lines,
            button = "[Take]",
        },
        create = function(x, y)
            local image = info.get_image(weapon.file, element)
            local tip, props = weapon.picture_length, get_props(tier, delay)
            local wand = create_weapon(name, image, weapon.grip, tip, weapon.id, slots, props, x, y, element)
            item_level.set(wand, level)
            return wand
        end,
    }
end

local function get_horse(horse, element, tier)
    local delay = get_delay(horse, element)
    local slots = get_slots(tier, MIN_MELEE_SLOTS)
    local level = item_level.get_found(tier)
    local name = get_name(horse, element, level, "Tamed")
    local image = info.get_horse_image(horse, element)
    local lines = {
        get_damage_text(horse, element, level),
        string.format("Speed: %+.0f%%", (horse.speed - 1) * 100),
        string.format("%s: %d px, %.0f stamina", horse.reach_name, horse.reach, horse.stamina),
    }
    for _, line in ipairs(horse.lines) do
        table.insert(lines, line)
    end
    table.insert(lines, element and element.description or "No element")
    table.insert(lines, "Slots: " .. slots)
    table.insert(lines, ON_HIT_TEXT)
    return {
        card = { title = name, image = image, lines = lines, button = "[Take]" },
        create = function(x, y)
            local props = get_props(tier, delay)
            local wand = create_weapon(name, image, { 8, 8 }, 15, horse.id, slots, props, x, y, element)
            item_level.set(wand, level)
            return wand
        end,
    }
end

-- "Resists ice 50%, melee 10%" and "Weak to fire 25%", only the most important ones have enough space.
local function get_resistance_lines(form)
    local texts = { {}, {} }
    for kind, percent in pairs(form.resistance) do
        table.insert(texts[percent > 0 and 1 or 2], { kind = kind, percent = math.abs(percent) })
    end
    local lines = {}
    for i, start in ipairs({ "Resists ", "Weak to " }) do
        table.sort(texts[i], function(a, b)
            if a.percent ~= b.percent then
                return a.percent > b.percent
            end
            return a.kind < b.kind
        end)
        local parts = {}
        for n = 1, math.min(#texts[i], 3 - i) do
            table.insert(parts, texts[i][n].kind .. " " .. texts[i][n].percent .. "%")
        end
        if #parts > 0 then
            table.insert(lines, start .. table.concat(parts, ", "))
        end
    end
    return lines
end

local function get_form(form, element, tier)
    local delay = get_delay(form, element)
    local slots = get_slots(tier, MIN_MELEE_SLOTS)
    local level = item_level.get_found(tier)
    local name = get_name(form, element, level, "Oaken")
    local image = info.get_form_image(form, element)
    local health = druid.get_max_health(form, level) * HP
    local lines = {
        get_damage_text(form, element, level),
        string.format("Health: %.0f, speed: %+.0f%%", health, (form.speed - 1) * 100),
    }
    for _, list in ipairs({ get_resistance_lines(form), form.lines, { form.ability_text } }) do
        for _, line in ipairs(list) do
            table.insert(lines, line)
        end
    end
    table.insert(lines, element and element.description or "No element")
    -- There is no space for more, the shop tells that hits cast the spells in them.
    table.insert(lines, "Slots: " .. slots)
    return {
        card = { title = name, image = image, lines = lines, button = "[Take]" },
        create = function(x, y)
            local props = get_props(tier, delay)
            local wand = create_weapon(name, image, { 5, 8 }, 15, form.id, slots, props, x, y, element)
            item_level.set(wand, level)
            return wand
        end,
    }
end

-- Melee weapons of older versions can have elements that only guns have now.
function items.replace_element(wand)
    local core = fitting.get_core(wand)
    local weapon = core ~= nil and info.get_weapon(core.id)
    -- Horses and animals never had them.
    if not weapon or weapon.is_horse or weapon.is_form then
        return
    end
    for _, card in ipairs(fitting.get_cards(wand)) do
        local element = gun_parts.get_element(card.id)
        if element ~= nil and element.instead ~= nil then
            local new = gun_parts.get_element(element.instead)
            fitting.remove_card(card.entity)
            fitting.add_card(wand, new.id, card.slot)
            local ez_wand = EZWand(wand)
            local image, grip = info.get_image(weapon.file, new), weapon.grip
            ez_wand:SetSprite(image, grip[1], grip[2], weapon.picture_length, 0)
            ez_wand:SetName(get_name(weapon, new, item_level.get(wand)), true)
            fitting.refresh(wand)
        end
    end
end

local function get_staff(summon, tier)
    local slots = get_slots(tier)
    local mana = 160 + 40 * tier
    local name = summon.name .. " Lv." .. item_level.clamp(tier)
    local lines = {
        summon.creature,
        summon.text,
        "Up to " .. math.floor(info.SUMMON_POINTS / summon.points) .. " at once",
        string.format("Health: %.0f%%", item_level.get_multiplier(tier, info.STAFF_HEALTH_GROWTH) * 100),
        string.format("Mana: %d of %d", summon.mana, mana),
        "Free slots: " .. slots - 1,
    }
    if not summon.is_peaceful then
        local damage = item_level.get_multiplier(tier, info.STAFF_DAMAGE_GROWTH)
        table.insert(lines, 4, string.format("Damage: %.0f%%", damage * 100))
        table.insert(lines, ON_HIT_TEXT)
    end
    return {
        card = {
            title = name,
            image = dir .. "staff_" .. summon.file .. ".png",
            lines = lines,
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
            local wand = create_weapon(name, image, { 7, 3 }, 15, summon.id, slots, props, x, y)
            item_level.set(wand, tier)
            return wand
        end,
    }
end

local function get_gun(gun, tier)
    local custom = gun_drops.roll_custom()
    custom.slots = math.min(MAX_SLOTS, math.max(custom.slots, get_slots(tier)))
    local level = item_level.get_found(tier)
    local card = gun_drops.get_card(gun, custom, level)
    card.button = "[Take]"
    return {
        card = card,
        create = function(x, y)
            return gun_drops.spawn_gun(gun, x, y, custom, level)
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

-- `create` is get_melee_weapon, get_horse or get_form. Not having one is as likely as every element.
local function with_random_element(create, thing, tier)
    local possible = elements.get_for("weapons")
    return create(thing, possible[Random(0, #possible)], tier)
end

-- What an enemy leaves behind for this class, `stage` is how many levels are done already.
function items.create_drop(class, stage, x, y)
    local tier = 1 + stage
    SetRandomSeed(x + GameGetFrameNum(), y + 17)
    if class == "warrior" then
        return with_random_element(get_melee_weapon, info.WEAPONS[Random(1, #info.WEAPONS)], tier).create(x, y - 4)
    elseif class == "tamer" then
        return with_random_element(get_horse, info.HORSES[Random(1, #info.HORSES)], tier).create(x, y - 4)
    elseif class == "druid" then
        return with_random_element(get_form, info.FORMS[Random(1, #info.FORMS)], tier).create(x, y - 4)
    elseif class == "summoner" then
        return get_staff(info.SUMMONS[Random(1, #info.SUMMONS)], tier).create(x, y - 4)
    elseif class == "gunner" then
        local guns = gun_drops.get_all_guns()
        return get_gun(guns[Random(1, #guns)], tier).create(x, y)
    elseif Random(1, 100) <= MAGE_WAND_CHANCE then
        return EntityLoad("data/entities/items/wand_level_0" .. math.min(6, tier) .. ".xml", x, y - 4)
    end
    return CreateItemActionEntity(GetRandomAction(x, y, math.min(6, tier), 1), x, y - 4)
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
            table.insert(result, with_random_element(get_melee_weapon, weapon, tier))
        end
    elseif class == "tamer" then
        for _, horse in ipairs(pick(info.HORSES, choices)) do
            table.insert(result, with_random_element(get_horse, horse, tier))
        end
    elseif class == "druid" then
        for _, form in ipairs(pick(info.FORMS, choices)) do
            table.insert(result, with_random_element(get_form, form, tier))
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
