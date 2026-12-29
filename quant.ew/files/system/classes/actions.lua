-- Attacks of warriors and summons of staffs. They can't be found anywhere, as the spawn probability is 0.
local dir = "mods/quant.ew/files/system/classes/"

local info = dofile_once(dir .. "info.lua")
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

for _, weapon in ipairs(info.WEAPONS) do
    local file = info.get_blade_file(weapon)
    add_action({
        id = weapon.id,
        name = string.upper(string.sub(weapon.name, 1, 1)) .. string.sub(weapon.name, 2),
        description = table.concat(weapon.lines, ". "),
        sprite = dir .. "icons/" .. weapon.file .. ".png",
        related_projectiles = { file },
        mana = 0,
        action = function()
            keep_only_particles()
            add_projectile(file)
        end,
    })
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
