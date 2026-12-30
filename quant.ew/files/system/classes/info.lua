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
            "+50% max health, -25% damage taken, +40% stamina",
            "Dashes through danger (Q)",
            "Every hit builds up fury, kills heal",
            "More damage costs 25% less for melee weapons",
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
            "More damage costs 25% less for guns",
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
    {
        id = "tamer",
        name = "Horse tamer",
        image = dir .. "horses/items/mustang.png",
        lines = {
            "Rides eight breeds of horses, each attacks in its own way.",
            "+25% max health, +30% stamina, rides 15% faster",
            "Nothing hurts you while your horse dashes or leaps",
            "More damage costs 25% less for horses",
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

-- In percent.
info.HEALTH = { warrior = 50, tamer = 25 }
info.RESISTANCE = { warrior = 25 }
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
-- Attacks of melee weapons and horses use it, see stamina.lua. Everyone has this much, some classes have more.
info.STAMINA = 100
info.MORE_STAMINA = { warrior = 40, tamer = 30 }
-- It comes back after this many frames without an attack, by this much per frame.
info.STAMINA_WAIT = 25
info.STAMINA_REGENERATION = 0.8
-- Whoever has used all of it has to wait until there is this much again.
info.STAMINA_RECOVERED = 40
info.MAGE_MANA = 25
info.GUNNER_RELOAD_SPEED = 1.4
info.TAMER_SPEED = 1.15

-- How much more damage they do for every level that was left behind. Guns, melee weapons and horses don't get better by
-- themselves, more damage has to be bought for them, see core/item_level.lua.
info.SPELL_GROWTH = 0.12
info.SUMMON_GROWTH = 0.12
-- How much more damage and health creatures have for every level of the staff.
info.STAFF_DAMAGE_GROWTH = 0.15
info.STAFF_HEALTH_GROWTH = 0.3
-- How much less more damage costs, for the weapons that were made for the class. In percent.
info.UPGRADE_DISCOUNT = 25
-- Same for the health of creatures.
info.SUMMON_HEALTH_GROWTH = 0.18

-- Weapons of warriors, melee.lua has how each type of `attack` works. All of them can have an element, see
-- gun_drops/elements.lua.
--   reach: in pixels. The tip of the picture is always exactly there, so everything it touches is hit.
--   delay: frames until the next attack
--   damage: of weapons of the first level
--   stamina: what an attack costs. For the flail and the yoyo it's for every frame, `throw_stamina` is for throwing it
--   dig: how large the holes are that it makes in blocks, in pixels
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
        damage = 0.14,
        stamina = 11,
        dig = 5,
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
        damage = 0.075,
        stamina = 5.5,
        dig = 3,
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
        damage = 0.16,
        stamina = 13,
        dig = 4,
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
        damage = 0.275,
        stamina = 22,
        dig = 7,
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
        damage = 0.65,
        stamina = 30,
        dig = 7,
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
        damage = 0.18,
        stamina = 0.35,
        throw_stamina = 12,
        dig = 5,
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
        damage = 0.15,
        stamina = 15,
        dig = 4,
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
        damage = 0.095,
        stamina = 0.3,
        dig = 3,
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

-- Horses are items like weapons: whoever holds one rides it, and every breed attacks in its own way, see
-- horse_attacks.lua. Values are the same as for weapons where they have the same name.
--   reach: how far the attack gets, `reach_name` is what that means for this breed
--   charge_speed: in pixels per second
--   trample: part of the damage when it only runs over somebody
--   speed, jump, fly: how fast it runs, how high it jumps and how fast it flies up, compared to walking
--   hint: shown when somebody rides one for the first time
-- Only for some attacks, all of them are parts of the damage if nothing else is written:
--   last: every third kick in a row
--   herd: `size` of it and its `power`, `distance` in pixels and `speed` in pixels per second
--   fill: how many pixels it has to move until the bar is full
--   weak: a kick with an empty bar
--   wave: waves in the ground, `wave_distance` is how much further than the kick they get
--   slow, fast: hits when it starts to gallop, and when it's as fast as it can be
--   foals: `size` of the swarm and its `power`, for every hit of one of them
--   glide: part of the energy for flying that isn't used
--   burst: everyone near an enemy that bursts
--   flames: standing in flames, they only hurt enemies
--   run_up: part of the reach that it charges before the light, `contact` is for running over somebody then
--   heal, heal_others: percent of max health that the rider gets for everyone who is hit, and teammates in the light
--   open: a leap with open coils
--   image, haunt: touching an image that was left behind, and images that charge
info.HORSES = {
    {
        id = "EW_HORSE_MUSTANG",
        file = "mustang",
        name = "mustang",
        attack = "kick",
        damage_type = "DAMAGE_MELEE",
        damage = 0.125,
        stamina = 10,
        dig = 5,
        reach = 36,
        reach_name = "Kick",
        delay = 24,
        knockback = 130,
        trample = 0.7,
        speed = 1.35,
        jump = 1.15,
        fly = 1,
        width = 5,
        last = 1.5,
        herd = { size = 3, power = 0.25, distance = 230, speed = 400 },
        lines = { "Kicks with its front hooves", "Every third kick in a row calls a wild herd" },
        hint = "Click to kick. Every third kick in a row is stronger and calls a wild herd",
    },
    {
        id = "EW_HORSE_DRAFT",
        file = "draft",
        name = "draft horse",
        attack = "back_kick",
        damage_type = "DAMAGE_MELEE",
        damage = 0.75,
        stamina = 20,
        dig = 9,
        reach = 44,
        reach_name = "Kick",
        delay = 40,
        knockback = 420,
        trample = 0.12,
        speed = 1.2,
        jump = 1.05,
        fly = 1,
        width = 7,
        fill = 520,
        weak = 0.12,
        wave = 0.3,
        wave_distance = 2.6,
        lines = { "Moving fills a bar, the kick uses all of it", "Strong kicks send waves through the ground" },
        hint = "Move to fill the bar below you, then click for a powerful kick with the hind legs",
    },
    {
        id = "EW_HORSE_RACEHORSE",
        file = "racehorse",
        name = "racehorse",
        attack = "gallop",
        damage_type = "DAMAGE_MELEE",
        damage = 0.25,
        stamina = 38,
        dig = 4,
        reach = 520,
        reach_name = "Gallop",
        charge_speed = 460,
        delay = 45,
        knockback = 70,
        crit = 5,
        trample = 0.5,
        speed = 1.6,
        jump = 1.2,
        fly = 1,
        width = 8,
        slow = 0.7,
        fast = 2,
        lines = { "Hold to gallop, aim back to turn around", "Hits harder the faster it gets" },
        hint = "Hold to gallop, and aim back to turn around. It hits harder the faster it gets",
    },
    {
        id = "EW_HORSE_PEGASUS",
        file = "pegasus",
        name = "pegasus",
        attack = "swarm",
        damage_type = "DAMAGE_MELEE",
        damage = 0.1,
        stamina = 22,
        dig = 4,
        reach = 200,
        reach_name = "Swarm",
        delay = 40,
        knockback = 90,
        trample = 0.7,
        speed = 1.3,
        jump = 1.3,
        fly = 1.45,
        width = 8,
        foals = { size = 4, power = 0.4 },
        glide = 0.6,
        lines = { "Four small winged horses follow it", "They attack around the cursor, flies longer" },
        hint = "Click to send the swarm to the cursor, they attack everyone there. Flying takes less energy",
    },
    {
        id = "EW_HORSE_NIGHTMARE",
        file = "nightmare",
        name = "nightmare",
        attack = "shadow",
        damage_type = "DAMAGE_CURSE",
        damage = 0.125,
        stamina = 20,
        dig = 5,
        reach = 130,
        reach_name = "Shadow",
        charge_speed = 620,
        delay = 44,
        knockback = 60,
        trample = 0.45,
        speed = 1.35,
        jump = 1.15,
        fly = 1,
        width = 8,
        burst = 0.4,
        flames = 0.25,
        lines = { "Marks everyone it rides through", "Dark flames burst out of them later" },
        hint = "Click to ride through enemies as a shadow. Dark flames burst out of them a moment later",
    },
    {
        id = "EW_HORSE_UNICORN",
        file = "unicorn",
        name = "unicorn",
        attack = "horn",
        damage_type = "DAMAGE_MELEE",
        damage = 0.15,
        stamina = 18,
        dig = 4,
        reach = 170,
        reach_name = "Light",
        charge_speed = 410,
        delay = 44,
        knockback = 80,
        crit = 10,
        trample = 0.45,
        speed = 1.3,
        jump = 1.2,
        fly = 1,
        width = 8,
        run_up = 0.36,
        contact = 0.4,
        heal = 1,
        heal_others = 3,
        lines = { "Its horn sends out light after a charge", "Hits heal you, the light heals teammates" },
        hint = "Click to charge, light comes out of the horn after that. It heals you and teammates",
    },
    {
        id = "EW_HORSE_COIL",
        file = "coil",
        name = "coil horse",
        attack = "spring",
        damage_type = "DAMAGE_MELEE",
        damage = 0.32,
        stamina = 22,
        dig = 5,
        reach = 130,
        reach_name = "Leap",
        delay = 30,
        knockback = 140,
        trample = 0.25,
        speed = 1.25,
        jump = 1.25,
        fly = 1,
        width = 8,
        open = 0.25,
        lines = { "Hops all the time, click to leap to the cursor", "Dense coils: higher and much more damage" },
        hint = "Click when its coils are pressed together to leap high and hit hard. Hold down to stop hopping",
    },
    {
        id = "EW_HORSE_GHOST",
        file = "ghost",
        name = "ghost horse",
        attack = "haunt",
        damage_type = "DAMAGE_CURSE",
        damage = 0.13,
        stamina = 18,
        dig = 4,
        reach = 80,
        reach_name = "Dash",
        charge_speed = 480,
        delay = 42,
        knockback = 80,
        trample = 0.3,
        speed = 1.35,
        jump = 1.2,
        fly = 1.1,
        width = 7,
        contact = 0.5,
        image = 0.35,
        haunt = 0.5,
        lines = { "Leaves images behind that hurt enemies", "Click to dash, then all images charge" },
        hint = "Images of it stay behind and hurt enemies. Click to dash, then all of them charge",
    },
}
for _, horse in ipairs(info.HORSES) do
    horse.is_horse = true
end

-- Attacks can't take less time than this part of `delay`.
info.MIN_DELAY = 0.55

-- Pictures for attacks are twice as large as the ones in the inventory. The rest depends on the reach.
info.LARGE = 2
function info.get_scale(weapon)
    if weapon.arm ~= nil then
        return (weapon.reach - weapon.arm) / (weapon.picture_length * info.LARGE)
    end
end

-- Half of the size of the large pictures of what flies, that's where their middle is.
info.HEADS = { flail_head = 9, boomerang = 13, yoyo = 7 }

-- See scripts/make_class_art.py.
info.TRAIL_SIZE = 48
info.TRAIL_SPANS = { 25, 50, 75 }

local function find(list, id)
    for _, thing in ipairs(list) do
        if thing.id == id then
            return thing
        end
    end
end

function info.get_horse(id)
    return find(info.HORSES, id)
end

function info.is_melee_weapon(id)
    return find(info.WEAPONS, id) ~= nil
end

-- Everything that attacks with melee.lua, also horses.
function info.get_weapon(id)
    return find(info.WEAPONS, id) or info.get_horse(id)
end

function info.get_blade_file(weapon)
    return dir .. "blades/" .. weapon.file .. ".xml"
end

function info.get_horse_image(horse, element)
    return dir .. "horses/items/" .. horse.file .. (element and "_" .. element.file or "") .. ".png"
end

-- There is a picture of everything for every element.
function info.get_image(name, element)
    return dir .. "weapons/" .. name .. (element and "_" .. element.file or "") .. ".png"
end

-- All creatures of one summoner together can't cost more points than this, the oldest ones leave if they do.
info.SUMMON_POINTS = 12
-- Hits of creatures cast the other spells of their staff, see on_hit.lua. Every creature has its own mana for that,
-- this is how much there is and how much comes back per second. Both grow with the level of the staff.
info.SUMMON_MANA = 60
info.SUMMON_MANA_CHARGE = 12

-- `sprite` is what the game's creature looks like, outlines.lua draws a line around it.
info.SUMMONS = {
    {
        id = "EW_SUMMON_WOLF",
        file = "wolf",
        icon = "data/ui_gfx/animal_icons/wolf.png",
        sprite = "data/enemies_gfx/wolf.xml",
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
        sprite = "data/enemies_gfx/shotgunner_weak.xml",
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
        sprite = "data/enemies_gfx/scavenger_smg.xml",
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
        sprite = "data/enemies_gfx/scavenger_heal.xml",
        name = "Staff of healing",
        creature = "Hiisi healer",
        text = "Heals the team, doesn't fight",
        is_peaceful = true,
        points = 6,
        mana = 110,
    },
    {
        id = "EW_SUMMON_SKULL",
        file = "skull",
        icon = "data/ui_gfx/animal_icons/skullfly.png",
        sprite = "data/enemies_gfx/skullfly.xml",
        name = "Staff of skulls",
        creature = "Flying skull",
        text = "Strong, burns with dark flames",
        points = 6,
        mana = 120,
    },
}

function info.get_summon(id)
    return find(info.SUMMONS, id)
end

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
    tamer = {
        "VAMPIRISM",
        "PROTECTION_MELEE",
        "CONTACT_DAMAGE",
        "NO_MORE_KNOCKBACK",
        "STAINLESS_ARMOUR",
        "SAVING_GRACE",
        "CRITICAL_HIT",
        "FASTER_WANDS",
        "EXTRA_MANA",
        "MANA_FROM_KILLS",
    },
}

return info
