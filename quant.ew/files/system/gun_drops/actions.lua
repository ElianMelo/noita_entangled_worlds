-- Shots of the dropped guns. Every shot costs mana, always cast spells would be free.
-- They can't be found anywhere else, as the spawn probability is 0.
local dir = "mods/quant.ew/files/system/gun_drops/"

local parts = dofile_once(dir .. "parts.lua")

local total = parts.total

local DAMAGE_TYPES =
    { "projectile", "melee", "electricity", "fire", "explosion", "ice", "slice", "healing", "curse", "drill" }

-- Bonuses of the game's spells are the same for every bullet, so they would be far too much for fast guns.
local function weaken_bonuses(shot)
    local part = math.min(1, shot.damage / parts.FULL_BONUS_DAMAGE)
    for _, damage_type in ipairs(DAMAGE_TYPES) do
        local field = "damage_" .. damage_type .. "_add"
        if c[field] ~= nil and c[field] > 0 then
            c[field] = c[field] * part
        end
    end
end

-- What elements add is a part of the damage of the shot.
local function add_element_damage(shot)
    for _, effects in ipairs(parts.fitted) do
        for damage_type, amount in pairs(effects.typed_damage or {}) do
            local field = "damage_" .. damage_type .. "_add"
            c[field] = c[field] + amount * shot.damage
        end
    end
end

local function add_shot(shot)
    local file = dir .. shot.projectile .. ".xml"
    table.insert(actions, {
        id = shot.id,
        name = shot.name,
        description = "Ammunition of a gun taken from an enemy",
        sprite = "data/ui_gfx/gun_actions/" .. shot.icon .. ".png",
        related_projectiles = { file, shot.count },
        type = ACTION_TYPE_PROJECTILE,
        spawn_level = "0",
        spawn_probability = "0",
        price = 100,
        mana = shot.mana,
        action = function()
            for _ = 1, shot.count * (1 + total("bullets")) do
                add_projectile(file)
            end
            c.spread_degrees = c.spread_degrees + shot.spread
            weaken_bonuses(shot)
            add_element_damage(shot)
            parts.change_delay(shot.delay)
            if #parts.fitted == 0 then
                return
            end
            c.spread_degrees = c.spread_degrees + total("spread")
            c.damage_critical_chance = c.damage_critical_chance + total("crit")
            c.damage_projectile_add = c.damage_projectile_add + shot.damage * total("damage") / 100
            c.speed_multiplier = c.speed_multiplier * (1 + total("speed") / 100)
            -- The normal cost has already been taken.
            mana = math.max(0, mana - shot.mana * total("mana") / 100)
        end,
    })
end

for _, shot in ipairs(parts.SHOTS) do
    add_shot(shot)
end
