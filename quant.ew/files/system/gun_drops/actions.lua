-- Shots of the dropped guns. Every shot costs mana, always cast spells would be free.
-- They can't be found anywhere else, as the spawn probability is 0.
local dir = "mods/quant.ew/files/system/gun_drops/"

local parts = dofile_once(dir .. "parts.lua")

-- How much elements and attachments that were drawn before the shot change it. See part_actions.lua.
local function total(effect)
    local sum = 0
    for _, effects in ipairs(parts.fitted) do
        sum = sum + (effects[effect] or 0)
    end
    return sum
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
            if #parts.fitted == 0 then
                return
            end
            c.spread_degrees = c.spread_degrees + total("spread")
            c.damage_critical_chance = c.damage_critical_chance + total("crit")
            c.damage_projectile_add = c.damage_projectile_add + shot.damage * total("damage") / 100
            c.speed_multiplier = c.speed_multiplier * (1 + total("speed") / 100)
            local delay = 1 + total("delay") / 100
            c.fire_rate_wait = math.floor(c.fire_rate_wait * delay + 0.5)
            current_reload_time = math.floor(current_reload_time * delay + 0.5)
            -- The normal cost has already been taken.
            mana = math.max(0, mana - shot.mana * total("mana") / 100)
        end,
    })
end

for _, shot in ipairs(parts.SHOTS) do
    add_shot(shot)
end
