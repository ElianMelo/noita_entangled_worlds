-- Everything the classes are made of. Used by their spells (actions.lua) too, so there can't be anything from the
-- rest of the mod in here.

local dir = "mods/quant.ew/files/system/classes/"

local info = {}

info.CLASSES = {
    {
        id = "warrior",
        name = "Warrior",
        image = dir .. "weapons/sword.png",
        lines = {
            "Fights up close with eight types of weapons.",
            "+50% max health, -25% damage taken",
            "Dashes through danger (Q)",
            "Every hit builds up fury, kills heal",
        },
    },
    {
        id = "mage",
        name = "Mage",
        image = "data/items_gfx/wands/custom/good_01.png",
        lines = {
            "Gets the best wands, and spells for them.",
            "+25% mana in all wands",
            "Spell damage grows with every level",
        },
    },
    {
        id = "gunner",
        name = "Gunner",
        image = "mods/quant.ew/files/system/gun_drops/smg.png",
        lines = {
            "Uses guns, and can buy attachments for them.",
            "40% faster reload",
            "Gun damage grows with every level",
        },
    },
    {
        id = "summoner",
        name = "Summoner",
        image = dir .. "staff_wolf.png",
        lines = {
            "Calls creatures that fight for the team.",
            "They follow you, and come along through portals.",
            "Creatures get stronger with every level",
        },
    },
}

function info.get_class(id)
    for _, class in ipairs(info.CLASSES) do
        if class.id == id then
            return class
        end
    end
end

info.WARRIOR_HEALTH = 50
info.WARRIOR_RESISTANCE = 25
-- Percent of max health for every kill.
info.KILL_HEAL = 3
-- Every hit adds this many percent damage, up to the maximum amount of hits. It ends if there is no hit for a while.
info.FURY_DAMAGE = 4
info.FURY_MAX = 10
info.FURY_FRAMES = 240
-- In frames, and pixels per second.
info.DASH_FRAMES = 9
info.DASH_COOLDOWN = 150
info.DASH_SPEED = 430
info.MAGE_MANA = 25
info.GUNNER_RELOAD_SPEED = 1.4

-- How much more damage they do for every level that was left behind.
info.MELEE_GROWTH = 0.35
info.SPELL_GROWTH = 0.12
info.GUN_GROWTH = 0.2
info.SUMMON_GROWTH = 0.35
-- Same for the health of creatures.
info.SUMMON_HEALTH_GROWTH = 0.6

-- Weapons of warriors, melee.lua has how each type of `attack` works. All of them can have an element, see
-- gun_drops/elements.lua.
--   reach: in pixels. The tip of the picture is always exactly there, so everything it touches is hit.
--   delay: frames until the next attack
--   grip, picture_length: where the hand is in the picture, and how much of it is in front of the hand
--   arm: how far away from the player it's held when it's swung, or thrust out completely
--   width: how far to each side of its middle it hits
--   trail: which kind of trail it leaves, see scripts/make_class_art.py
--   head_size: diameter of what flies
--   parry: what happens to shots of enemies that the weapon touches
--   holds: something happens while the button is held
--   single: the next attack can't start before the last one is over
info.WEAPONS = {
    {
        id = "EW_MELEE_SWORD",
        file = "sword",
        name = "broadsword",
        attack = "combo",
        damage_type = "DAMAGE_SLICE",
        damage = 0.5,
        reach = 52,
        delay = 18,
        knockback = 70,
        parry = "reflect",
        arm = 7,
        width = 5,
        trail = "blade",
        grip = { 3, 2 },
        picture_length = 18,
        lines = { "Two wide swings, then a lunge", "Sends enemy shots back" },
    },
    {
        id = "EW_MELEE_DAGGER",
        file = "dagger",
        name = "dagger",
        attack = "stab",
        damage_type = "DAMAGE_SLICE",
        damage = 0.28,
        reach = 36,
        delay = 9,
        knockback = 15,
        crit = 5,
        backstab = 2.5,
        arm = 8,
        width = 4,
        grip = { 2, 2 },
        picture_length = 10,
        lines = { "Very fast stabs", "2.5x damage from behind" },
    },
    {
        id = "EW_MELEE_SPEAR",
        file = "spear",
        name = "spear",
        attack = "thrust",
        damage_type = "DAMAGE_SLICE",
        damage = 0.55,
        reach = 84,
        delay = 22,
        knockback = 90,
        tip = 1.5,
        arm = 26,
        width = 5,
        grip = { 10, 2 },
        picture_length = 22,
        lines = { "Pokes through everyone in a line", "1.5x damage at the tip" },
    },
    {
        id = "EW_MELEE_AXE",
        file = "axe",
        name = "greataxe",
        attack = "whirl",
        damage_type = "DAMAGE_SLICE",
        damage = 1,
        reach = 54,
        delay = 36,
        knockback = 110,
        parry = "destroy",
        arm = 7,
        width = 9,
        trail = "head",
        grip = { 3, 6 },
        picture_length = 14,
        lines = { "Hits everyone around you", "Destroys enemy shots" },
    },
    {
        id = "EW_MELEE_HAMMER",
        file = "hammer",
        name = "war hammer",
        attack = "smash",
        damage_type = "DAMAGE_MELEE",
        damage = 2.4,
        reach = 52,
        delay = 24,
        knockback = 190,
        parry = "destroy",
        charge = 45,
        wave = 0.5,
        holds = true,
        single = true,
        arm = 7,
        width = 9,
        trail = "head",
        grip = { 3, 5 },
        picture_length = 15,
        lines = { "Hold to wind up, release to smash", "Shakes the ground and breaks rock" },
    },
    {
        id = "EW_MELEE_FLAIL",
        file = "flail",
        name = "flail",
        attack = "flail",
        damage_type = "DAMAGE_MELEE",
        damage = 0.65,
        reach = 36,
        delay = 12,
        knockback = 80,
        spin = 0.6,
        throw = 120,
        holds = true,
        single = true,
        grip = { 2, 2 },
        picture_length = 14,
        head_size = 16,
        lines = { "Hold to spin it around you", "Release to throw it" },
    },
    {
        id = "EW_MELEE_BOOMERANG",
        file = "boomerang",
        name = "boomerang",
        attack = "boomerang",
        damage_type = "DAMAGE_PROJECTILE",
        damage = 0.5,
        reach = 140,
        delay = 10,
        knockback = 50,
        single = true,
        grip = { 2, 6 },
        picture_length = 11,
        head_size = 22,
        lines = { "Flies through enemies", "Hits again on the way back" },
    },
    {
        id = "EW_MELEE_YOYO",
        file = "yoyo",
        name = "yoyo",
        attack = "yoyo",
        damage_type = "DAMAGE_PROJECTILE",
        damage = 0.34,
        reach = 95,
        delay = 14,
        knockback = 25,
        spin_frames = 240,
        holds = true,
        single = true,
        grip = { 0, 3 },
        picture_length = 7,
        head_size = 13,
        lines = { "Hold to let it follow the cursor", "Hits 5 times per second" },
    },
}

-- Pictures for attacks are twice as large as the ones in the inventory. The rest depends on the reach.
info.LARGE = 2
for _, weapon in ipairs(info.WEAPONS) do
    if weapon.arm ~= nil then
        weapon.scale = (weapon.reach - weapon.arm) / (weapon.picture_length * info.LARGE)
    end
end

-- Half of the size of the large pictures of what flies, that's where their middle is.
info.HEADS = { flail_head = 9, boomerang = 13, yoyo = 7 }

-- See scripts/make_class_art.py.
info.TRAIL_SIZE = 48
info.TRAIL_SPANS = { 25, 50, 75 }

function info.get_weapon(id)
    for _, weapon in ipairs(info.WEAPONS) do
        if weapon.id == id then
            return weapon
        end
    end
end

function info.get_blade_file(weapon)
    return dir .. "blades/" .. weapon.file .. ".xml"
end

-- There is a picture of everything for every element.
function info.get_image(name, element)
    return dir .. "weapons/" .. name .. (element and "_" .. element.file or "") .. ".png"
end

-- All creatures of one summoner together can't cost more points than this, the oldest ones leave if they do.
info.SUMMON_POINTS = 12

info.SUMMONS = {
    {
        id = "EW_SUMMON_WOLF",
        file = "wolf",
        icon = "data/ui_gfx/animal_icons/wolf.png",
        name = "Staff of wolves",
        creature = "Wolf",
        text = "Fast, bites enemies",
        points = 3,
        mana = 60,
    },
    {
        id = "EW_SUMMON_GUARD",
        file = "guard",
        icon = "data/ui_gfx/animal_icons/shotgunner_weak.png",
        name = "Staff of guards",
        creature = "Hiisi guard",
        text = "Has a shotgun",
        points = 4,
        mana = 80,
    },
    {
        id = "EW_SUMMON_RIFLEMAN",
        file = "rifleman",
        icon = "data/ui_gfx/animal_icons/scavenger_smg.png",
        name = "Staff of riflemen",
        creature = "Hiisi rifleman",
        text = "Flies, and shoots from far away",
        points = 4,
        mana = 90,
    },
    {
        id = "EW_SUMMON_HEALER",
        file = "healer",
        icon = "data/ui_gfx/animal_icons/scavenger_heal.png",
        name = "Staff of healing",
        creature = "Hiisi healer",
        text = "Heals the team, doesn't fight",
        points = 6,
        mana = 110,
    },
    {
        id = "EW_SUMMON_SKULL",
        file = "skull",
        icon = "data/ui_gfx/animal_icons/skullfly.png",
        name = "Staff of skulls",
        creature = "Flying skull",
        text = "Strong, burns with dark flames",
        points = 6,
        mana = 120,
    },
}

function info.get_orb_file(summon)
    return dir .. "summons/" .. summon.file .. "_orb.xml"
end

function info.get_creature_file(summon)
    return dir .. "summons/" .. summon.file .. ".xml"
end

-- Perks that are only useful for some classes, others don't get them. Everyone can get the ones that aren't here.
info.PERKS = {
    warrior = {
        "VAMPIRISM",
        "PROTECTION_MELEE",
        "STRONG_KICK",
        "REVENGE_EXPLOSION",
        "REVENGE_TENTACLE",
        "REVENGE_BULLET",
        "CONTACT_DAMAGE",
        "LOW_HP_DAMAGE_BOOST",
        "STAINLESS_ARMOUR",
        "SAVING_GRACE",
        "NO_MORE_KNOCKBACK",
        "CRITICAL_HIT",
        "FASTER_WANDS",
    },
    mage = {
        "EDIT_WANDS_EVERYWHERE",
        "WAND_EXPERIMENTER",
        "ABILITY_ACTIONS_MATERIALIZED",
        "UNLIMITED_SPELLS",
        "EXTRA_MANA",
        "NO_MORE_SHUFFLE",
        "ALWAYS_CAST",
        "WAND_RADAR",
        "MANA_FROM_KILLS",
        "EXTRA_SLOTS",
        "FASTER_WANDS",
        "PROJECTILE_HOMING",
        "DUPLICATE_PROJECTILE",
        "CRITICAL_HIT",
    },
    gunner = {
        "FASTER_WANDS",
        "PROJECTILE_HOMING",
        "DUPLICATE_PROJECTILE",
        "LOWER_SPREAD",
        "LOW_RECOIL",
        "BOUNCE",
        "FAST_PROJECTILES",
        "LASER_AIM",
        "EXTRA_KNOCKBACK",
        "CRITICAL_HIT",
        "EXTRA_MANA",
    },
    summoner = {
        "ANGRY_GHOST",
        "HUNGRY_GHOST",
        "DEATH_GHOST",
        "HOMUNCULUS",
        "LUKKI_MINION",
        "GENOME_MORE_LOVE",
        "PLAGUE_RATS",
        "VOMIT_RATS",
        "REVENGE_RATS",
        "EXTRA_MANA",
        "MANA_FROM_KILLS",
    },
}

return info
