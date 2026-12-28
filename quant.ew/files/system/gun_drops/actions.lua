-- Shots of the dropped guns. Every shot costs mana, always cast spells would be free.
-- They can't be found anywhere else, as the spawn probability is 0.
local dir = "mods/quant.ew/files/system/gun_drops/"

local function add_shot(id, name, icon, mana, projectile, count, spread)
    table.insert(actions, {
        id = id,
        name = name,
        description = "Ammunition of a gun taken from an enemy",
        sprite = "data/ui_gfx/gun_actions/" .. icon .. ".png",
        related_projectiles = { dir .. projectile .. ".xml", count },
        type = ACTION_TYPE_PROJECTILE,
        spawn_level = "0",
        spawn_probability = "0",
        price = 100,
        mana = mana,
        action = function()
            for _ = 1, count do
                add_projectile(dir .. projectile .. ".xml")
            end
            c.spread_degrees = c.spread_degrees + spread
        end,
    })
end

add_shot("EW_GUN_RIFLE", "Rifle shot", "bullet", 8, "rifle_bullet", 1, 2)
add_shot("EW_GUN_SHOTGUN", "Shotgun shot", "buckshot", 30, "shotgun_pellet", 4, 14)
add_shot("EW_GUN_SNIPER", "Sniper shot", "heavy_bullet", 60, "sniper_bullet", 1, 0)
