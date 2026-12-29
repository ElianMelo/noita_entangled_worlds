-- One boss for every level. Also used by boss.lua, so there can't be anything from the rest of the mod in here.
--   health: what players see, with one player
--   gold: everyone gets this much
--   shots: attacks besides the ones that the creature already has. `every` is in frames. "ring" shoots in all
--          directions, "aim" at the closest player with `spread` degrees between the shots.
--   minions: creatures that it calls, `limit` of them at once and `total` in the whole fight, so that nobody can earn
--            gold forever

local dir = "mods/quant.ew/files/system/boss_arenas/"
local PROJECTILES = "data/entities/projectiles/"

local bosses = {
    {
        file = "slime",
        name = "The Slime Mother",
        health = 350,
        gold = 150,
        shots = {
            { kind = "aim", projectile = PROJECTILES .. "orb_twitchy.xml", count = 3, spread = 16, every = 150 },
        },
        minions = { files = { "miniblob" }, count = 2, limit = 5, total = 14, every = 330 },
    },
    {
        file = "hive",
        name = "The Hive Queen",
        health = 600,
        gold = 250,
        shots = {
            { kind = "ring", projectile = PROJECTILES .. "fireball_bigfirebug.xml", count = 8, every = 260 },
        },
        minions = { files = { "firebug" }, count = 2, limit = 4, total = 14, every = 360 },
    },
    {
        file = "frost",
        name = "The Frost Warden",
        health = 1000,
        gold = 400,
        shots = {
            { kind = "aim", projectile = PROJECTILES .. "orb_blue.xml", count = 3, spread = 14, every = 140 },
            { kind = "ring", projectile = PROJECTILES .. "orb_twitchy.xml", count = 10, every = 380 },
        },
        minions = { files = { "wolf" }, count = 2, limit = 4, total = 12, every = 400 },
    },
    {
        file = "warlord",
        name = "The Hiisi Warlord",
        health = 1500,
        gold = 600,
        shots = {
            {
                kind = "aim",
                projectile = PROJECTILES .. "machinegun_bullet_slow.xml",
                count = 5,
                spread = 7,
                every = 100,
            },
        },
        minions = { files = { "scavenger_smg", "shotgunner" }, count = 2, limit = 4, total = 12, every = 420 },
    },
    {
        file = "elder",
        name = "The Jungle Elder",
        health = 2100,
        gold = 850,
        shots = {
            { kind = "aim", projectile = PROJECTILES .. "orb_green.xml", count = 3, spread = 18, every = 130 },
            { kind = "ring", projectile = PROJECTILES .. "orb_twitchy.xml", count = 14, every = 340 },
        },
        minions = { files = { "frog_big", "frog" }, count = 3, limit = 6, total = 16, every = 380 },
    },
    {
        file = "machine",
        name = "The War Machine",
        health = 2800,
        gold = 1100,
        shots = {
            { kind = "aim", projectile = PROJECTILES .. "rocket_tank.xml", count = 2, spread = 20, every = 170 },
            { kind = "ring", projectile = PROJECTILES .. "machinegun_bullet_slow.xml", count = 16, every = 300 },
        },
        minions = { files = { "drone_physics" }, count = 2, limit = 4, total = 12, every = 440 },
    },
    {
        file = "storm",
        name = "The Storm Lord",
        health = 3800,
        gold = 1400,
        shots = {
            { kind = "aim", projectile = PROJECTILES .. "orb_purple.xml", count = 5, spread = 14, every = 120 },
            { kind = "ring", projectile = PROJECTILES .. "orb_blue.xml", count = 14, every = 320 },
        },
        minions = { files = { "skullfly", "wraith" }, count = 2, limit = 4, total = 12, every = 440 },
    },
}

for _, boss in ipairs(bosses) do
    boss.path = dir .. "bosses/" .. boss.file .. ".xml"
end

return bosses
