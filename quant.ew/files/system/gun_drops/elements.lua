-- Elements of guns, and of the weapons of warriors. Also used by spells, so there can't be anything from the rest of
-- the mod in here.
--   gun_name: how weapons with it are called
--   effects: how it changes shots of guns, see parts.lua
--   game_effect: file and name of what whoever is hit gets
--   damage: additional damage by type, as a part of what the shot or the weapon does
--   knockback: how far whoever is hit is thrown
--   child: put on whoever is hit, only one at once
--   spawn: appears where somebody was hit
--   trail: particles of the shot, `melee_trail` if weapons of warriors have others
--   wave: hits of weapons also hurt everyone near whoever was hit, by this part of the damage
--   only_for: "guns" or "weapons" if the others can't have it, `instead` is what weapons use then
--   colors: light, middle and dark, same as in scripts/make_class_art.py

local dir = "mods/quant.ew/files/system/gun_drops/"
local own = dir .. "elements/"
local MISC = "data/entities/misc/"
local PARTICLES = "data/entities/particles/"

local elements = {
    {
        id = "EW_GUN_POISON",
        file = "poison",
        name = "Poison",
        description = "Poisons whoever is hit",
        gun_name = "Toxic",
        icon = "poison_trail",
        effects = { mana = 20 },
        game_effect = { MISC .. "effect_apply_poison.xml", "POISON" },
        trail = PARTICLES .. "tinyspark_green.xml",
    },
    {
        id = "EW_GUN_FIRE",
        file = "fire",
        name = "Fire",
        description = "Sets whoever is hit on fire",
        gun_name = "Incendiary",
        icon = "burn_trail",
        effects = { mana = 20 },
        game_effect = { MISC .. "effect_apply_on_fire.xml", "ON_FIRE" },
        trail = dir .. "fire_trail.xml",
        -- That one is real fire, it would burn whoever swings the weapon.
        melee_trail = own .. "fire_trail.xml",
    },
    {
        id = "EW_GUN_ICE",
        file = "ice",
        name = "Ice",
        description = "Freezes whoever is hit",
        gun_name = "Frost",
        icon = "freeze",
        effects = { mana = 30 },
        game_effect = { MISC .. "effect_frozen.xml", "FROZEN" },
        damage = { ice = 0.25 },
        trail = PARTICLES .. "freeze_charge.xml",
    },
    {
        -- Explosions right next to the player hurt them more than anyone else, so melee weapons don't have it.
        id = "EW_GUN_EXPLOSIVE",
        only_for = "guns",
        instead = "EW_GUN_SHOCKWAVE",
        file = "explosive",
        name = "Explosive",
        description = "Explodes on hits",
        gun_name = "Explosive",
        icon = "explosive_projectile",
        effects = { mana = 50, delay = 20 },
        -- Bullets explode by themselves.
        explosion_radius = 8,
        damage = { explosion = 0.35 },
    },
    {
        id = "EW_GUN_SHOCKWAVE",
        only_for = "weapons",
        file = "shockwave",
        name = "Shockwave",
        description = "Hits also hurt enemies nearby and throw them back, players are safe",
        gun_name = "Thunderous",
        icon = "knockback",
        effects = {},
        knockback = 1,
        wave = 0.45,
        spawn = own .. "shockwave.xml",
        trail = own .. "shockwave_trail.xml",
    },
    {
        id = "EW_GUN_ELECTRIC",
        file = "electric",
        name = "Electricity",
        description = "Stuns for a moment, often critical on wet enemies",
        gun_name = "Shock",
        icon = "electric_charge",
        effects = { mana = 30 },
        game_effect = { own .. "shock.xml", "ELECTROCUTION" },
        damage = { electricity = 0.2 },
        wet_crit = 30,
        trail = PARTICLES .. "electricity.xml",
    },
    {
        id = "EW_GUN_WATER",
        file = "water",
        name = "Water",
        description = "Soaks enemies and pushes them back",
        gun_name = "Tidal",
        icon = "water_trail",
        effects = { mana = 10 },
        game_effect = { MISC .. "effect_apply_wet.xml", "WET" },
        knockback = 2,
        trail = own .. "water_trail.xml",
    },
    {
        id = "EW_GUN_NATURE",
        file = "nature",
        name = "Nature",
        description = "Vines slow down whoever is hit",
        gun_name = "Thorn",
        icon = "spore_pod",
        effects = { mana = 15 },
        child = own .. "vines.xml",
        trail = own .. "nature_trail.xml",
    },
    {
        id = "EW_GUN_EARTH",
        file = "earth",
        name = "Earth",
        description = "Heavy hits",
        gun_name = "Stone",
        icon = "summon_rock",
        effects = { damage = 30, speed = -15, mana = 20 },
        knockback = 1.5,
        trail = own .. "earth_trail.xml",
    },
    {
        id = "EW_GUN_WIND",
        file = "wind",
        name = "Wind",
        description = "Fast, and blows enemies away",
        gun_name = "Gale",
        icon = "air_bullet",
        effects = { delay = -12, speed = 30, damage = -5 },
        knockback = 4,
        trail = own .. "wind_trail.xml",
    },
    {
        id = "EW_GUN_ACID",
        file = "acid",
        name = "Acid",
        description = "Whoever is hit takes 30% more damage for 5 seconds",
        gun_name = "Acid",
        icon = "acid_trail",
        effects = { mana = 30 },
        child = own .. "corrosion.xml",
        trail = own .. "acid_trail.xml",
    },
    {
        id = "EW_GUN_LIGHT",
        file = "light",
        name = "Light",
        description = "Blinds enemies, 10% more critical hits",
        gun_name = "Radiant",
        icon = "light",
        effects = { crit = 10, mana = 25 },
        game_effect = { own .. "blind.xml", "BLINDNESS" },
        trail = own .. "light_trail.xml",
    },
    {
        id = "EW_GUN_VOID",
        file = "void",
        name = "Void",
        description = "Eats up the health of enemies for 4 seconds, nothing resists it",
        gun_name = "Void",
        icon = "curse",
        effects = { mana = 45, delay = 5 },
        child = own .. "void.xml",
        trail = own .. "void_trail.xml",
    },
    {
        id = "EW_GUN_BLACK_HOLE",
        file = "black_hole",
        name = "Black hole",
        description = "Hits open a small black hole that pulls enemies in",
        gun_name = "Singularity",
        icon = "black_hole",
        effects = { mana = 70, delay = 15 },
        spawn = own .. "black_hole.xml",
        trail = own .. "black_hole_trail.xml",
    },
}

-- What an element adds to a shot, `shot` is the same as `c` in gun_actions.lua.
local function change_shot(element, shot)
    if element.game_effect ~= nil then
        shot.game_effect_entities = shot.game_effect_entities .. element.game_effect[1] .. ","
    end
    shot.explosion_radius = shot.explosion_radius + (element.explosion_radius or 0)
    shot.knockback_force = shot.knockback_force + (element.knockback or 0)
    if element.child ~= nil or element.spawn ~= nil or element.wet_crit ~= nil then
        -- Has a HitEffectComponent that does it.
        shot.extra_entities = shot.extra_entities .. element.hit_file .. ","
    end
    if element.trail ~= nil then
        shot.extra_entities = shot.extra_entities .. element.trail .. ","
    end
end

-- What guns or weapons can have, `kind` is the one from `only_for`.
function elements.get_for(kind)
    local list = {}
    for _, element in ipairs(elements) do
        if element.only_for == nil or element.only_for == kind then
            table.insert(list, element)
        end
    end
    return list
end

for _, element in ipairs(elements) do
    element.hit_file = own .. element.file .. "_hit.xml"
    -- The shot adds it, it knows how strong it is.
    element.effects.typed_damage = element.damage
    element.on_shot = function(shot)
        change_shot(element, shot)
    end
end

return elements
