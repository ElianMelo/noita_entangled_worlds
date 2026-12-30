-- Attacks of warriors, horses and animals of druids, and summons of staffs. They can't be found anywhere, as the spawn
-- probability is 0.
local dir = "mods/quant.ew/files/system/classes/"

local info = dofile_once(dir .. "info.lua")
local horse_parts = dofile_once(dir .. "horse_parts.lua")
local melee_parts = dofile_once(dir .. "melee_parts.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local function add_action(action)
    action.type = ACTION_TYPE_PROJECTILE
    action.spawn_level = "0"
    action.spawn_probability = "0"
    action.price = 100
    table.insert(actions, action)
end

local function remove_entity(file)
    local start, finish = string.find(c.extra_entities, file .. ",", 1, true)
    if start ~= nil then
        c.extra_entities = string.sub(c.extra_entities, 1, start - 1) .. string.sub(c.extra_entities, finish + 1)
    end
end

-- Parts can only change the time between attacks here, melee.lua does the rest. What elements change is already in the
-- wand, see items.lua.
local function change_delay(weapon)
    local percent = 0
    for _, effects in ipairs(parts.fitted) do
        if effects.is_melee then
            percent = percent + (effects.delay or 0)
        end
    end
    local multiplier = parts.get_delay_multiplier(percent)
    -- Other spells can't make weapons much faster.
    local min = math.floor(weapon.delay * info.MIN_DELAY + 0.5)
    c.fire_rate_wait = math.max(min, math.floor(c.fire_rate_wait * multiplier + 0.5))
    current_reload_time = math.max(min, math.floor(current_reload_time * multiplier + 0.5))
end

-- What elements add to bullets isn't needed, melee.lua does it with what is hit. Only the particles stay.
local function keep_only_particles()
    for _, effects in ipairs(parts.fitted) do
        for _, element in ipairs(parts.ELEMENTS) do
            if element.effects == effects then
                remove_entity(element.hit_file)
                if element.melee_trail ~= nil then
                    if element.trail ~= nil then
                        remove_entity(element.trail)
                    end
                    c.extra_entities = c.extra_entities .. element.melee_trail .. ","
                end
            end
        end
    end
    c.explosion_radius = 0
    c.damage_explosion_add = 0
end

local function add_weapon(weapon, icon)
    local file = info.get_blade_file(weapon)
    add_action({
        id = weapon.id,
        name = string.upper(string.sub(weapon.name, 1, 1)) .. string.sub(weapon.name, 2),
        description = table.concat(weapon.lines, ". "),
        sprite = icon,
        related_projectiles = { file },
        mana = 0,
        action = function()
            keep_only_particles()
            change_delay(weapon)
            add_projectile(file)
        end,
    })
end

for _, weapon in ipairs(info.WEAPONS) do
    add_weapon(weapon, dir .. "icons/" .. weapon.file .. ".png")
end
for _, horse in ipairs(info.HORSES) do
    add_weapon(horse, info.get_horse_image(horse))
end

for _, form in ipairs(info.FORMS) do
    add_weapon(form, info.get_form_image(form))
end

for _, kit in ipairs({ melee_parts, horse_parts }) do
    for _, category in ipairs(kit.CATEGORIES) do
        for _, part in ipairs(kit.ATTACHMENTS[category.id]) do
            table.insert(actions, parts.get_action(part, part.icon))
        end
    end
end

for _, summon in ipairs(info.SUMMONS) do
    local file = info.get_orb_file(summon)
    add_action({
        id = summon.id,
        name = summon.name,
        description = "Calls a creature that fights for you",
        sprite = summon.icon,
        related_projectiles = { file },
        mana = summon.mana,
        action = function()
            add_projectile(file)
        end,
    })
end
