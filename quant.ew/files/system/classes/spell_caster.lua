-- Casts spells without a wand, from any place in the world. The game can only do that for wands, so this runs the
-- game's own gun.lua here: it decides what a list of spells does, and the shots are created by this file.
--
-- gun.lua gets its own set of global variables, otherwise it would mix up its variables with the ones of the mod.

local caster = {}

local GUN = "data/scripts/gun/gun.lua"
-- Some spells multiply others. One cast can't create more shots than this.
local MAX_SHOTS = 16
local MAX_SPEED_MULTIPLIER = 20

local DAMAGE_TYPES = { "melee", "electricity", "fire", "ice", "slice", "healing", "curse", "drill" }

local gun
-- What is cast at the moment: `shooter`, `frame` and the `shots` that were created.
local current
-- Shots that belong to the same call of draw_shot, they are changed by the same spells.
local groups = {}

---- The game's functions for gun.lua

local function load_into(env, file)
    local chunk = assert(loadstring(ModTextFileGetContent(file), "@" .. file))
    local result = setfenv(chunk, env)()
    for _, append in ipairs(ModLuaFileGetAppends(file) or {}) do
        load_into(env, append)
    end
    return result
end

local function begin_group()
    table.insert(groups, {})
end

local function end_group()
    table.remove(groups)
end

local function copy(source)
    local target = {}
    for key, value in pairs(source) do
        target[key] = value
    end
    return target
end

local function create_gun()
    local env = setmetatable({}, { __index = _G })
    local loaded = {}
    env._G = env
    function env.dofile(file)
        return load_into(env, file)
    end
    function env.dofile_once(file)
        if loaded[file] == nil then
            loaded[file] = { load_into(env, file) }
        end
        return loaded[file][1]
    end

    function env.GetUpdatedEntityID()
        return current.shooter
    end
    -- Spells use it for random numbers, those have to be the same for everyone.
    function env.GameGetFrameNum()
        return current.frame
    end
    function env.BeginProjectile(file)
        if #current.shots < MAX_SHOTS then
            local shot = { file = file }
            table.insert(current.shots, shot)
            table.insert(groups[#groups], shot)
        end
    end
    -- What a trigger contains is cast at once, whatever was hit is right here.
    env.BeginTriggerTimer = begin_group
    env.BeginTriggerHitWorld = begin_group
    env.BeginTriggerDeath = begin_group
    env.EndTrigger = end_group
    function env.SetProjectileConfigs()
        local config = copy(env.c)
        for _, shot in ipairs(groups[#groups]) do
            shot.config = shot.config or config
        end
        -- The last one is for everything that isn't in a trigger.
        current.config = config
    end
    function env.ActionUsesRemainingChanged()
        return true
    end
    for _, name in ipairs({
        "EndProjectile",
        "RegisterGunAction",
        "RegisterGunShotEffects",
        "RegisterGun",
        "Reflection_RegisterProjectile",
        "StartReload",
        "ActionUsed",
        "OnActionPlayed",
        "OnNotEnoughManaForAction",
        "LogAction",
        "BaabInstruction",
        "print",
    }) do
        env[name] = function() end
    end
    load_into(env, GUN)
    return env
end

-- Decides what these spells do. `spells` is a list of tables with an `id`, and `uses` for those that run out. All of
-- them are drawn at once. Returns:
--   shots: list of `file` and `config`, which is the same as `c` in the game's gun_actions.lua
--   config: the one for everything together, also if there are no shots
--   mana: how much is left
--   used: numbers of the spells that were cast
function caster.evaluate(spells, shooter, mana, frame)
    current = { shooter = shooter, frame = frame, shots = {} }
    groups = { {} }
    gun = gun or create_gun()

    local state = {}
    gun.ConfigGunActionInfo_Init(state)
    gun.state_from_game = state
    current.config = copy(state)
    gun._clear_deck(false)
    for i, spell in ipairs(spells) do
        gun._add_card_to_deck(spell.id, i, spell.uses or -1, true)
    end
    gun.gun.actions_per_round = #spells
    gun.gun.shuffle_deck_when_empty = false
    gun._start_shot(mana)
    -- Spells of other mods could need something that isn't there, the hit shouldn't fail because of that.
    local ok, message = pcall(gun._draw_actions_for_shot, false)
    if not ok then
        print("Could not cast spells of a hit: " .. tostring(message))
        current.shots = {}
    end

    local result = { shots = current.shots, config = current.config, mana = math.max(0, gun.mana), used = {} }
    for _, action in ipairs(gun.hand) do
        if action.inventoryitem_id ~= nil then
            table.insert(result.used, action.inventoryitem_id)
        end
    end
    return result
end

---- Shots

local function add(component, field, amount)
    if amount ~= nil and amount ~= 0 then
        ComponentSetValue2(component, field, ComponentGetValue2(component, field) + amount)
    end
end

local function add_to_object(component, object, field, amount)
    if amount ~= nil and amount ~= 0 then
        local value = ComponentObjectGetValue2(component, object, field) or 0
        ComponentObjectSetValue2(component, object, field, value + amount)
    end
end

-- Has to be called before it's shot, the game does the same for shots of wands.
local function change_projectile(entity, config)
    for file in string.gmatch(config.extra_entities or "", "[^,]+") do
        EntityLoadToEntity(file, entity)
    end
    local velocity = EntityGetFirstComponentIncludingDisabled(entity, "VelocityComponent")
    if velocity ~= nil then
        add(velocity, "gravity_y", config.gravity)
    end
    local projectile = EntityGetFirstComponentIncludingDisabled(entity, "ProjectileComponent")
    if projectile == nil then
        return
    end
    add(projectile, "damage", config.damage_projectile_add)
    for _, damage_type in ipairs(DAMAGE_TYPES) do
        add_to_object(projectile, "damage_by_type", damage_type, config["damage_" .. damage_type .. "_add"])
    end
    add_to_object(projectile, "config_explosion", "damage", config.damage_explosion_add)
    if config.explosion_radius ~= 0 then
        local radius = ComponentObjectGetValue2(projectile, "config_explosion", "explosion_radius") or 0
        ComponentObjectSetValue2(
            projectile,
            "config_explosion",
            "explosion_radius",
            math.max(0, radius + config.explosion_radius)
        )
    end
    add_to_object(projectile, "damage_critical", "chance", config.damage_critical_chance)
    add(projectile, "knockback_force", config.knockback_force)
    add(projectile, "bounces_left", config.bounces)
    if ComponentGetValue2(projectile, "lifetime") > 0 and config.lifetime_add ~= 0 then
        ComponentSetValue2(
            projectile,
            "lifetime",
            math.max(1, ComponentGetValue2(projectile, "lifetime") + config.lifetime_add)
        )
    end
    local speed = math.max(0, math.min(MAX_SPEED_MULTIPLIER, config.speed_multiplier))
    for _, field in ipairs({ "speed_min", "speed_max" }) do
        ComponentSetValue2(projectile, field, ComponentGetValue2(projectile, field) * speed)
    end
    if (config.game_effect_entities or "") ~= "" then
        local effects = ComponentGetValue2(projectile, "damage_game_effect_entities") or ""
        ComponentSetValue2(projectile, "damage_game_effect_entities", effects .. config.game_effect_entities)
    end
    if config.damage_null_all > 0 then
        ComponentSetValue2(projectile, "damage", 0)
    end
    -- These appear right next to the player.
    ComponentSetValue2(projectile, "friendly_fire", false)
    ComponentSetValue2(projectile, "explosion_dont_damage_shooter", true)
    ComponentSetValue2(projectile, "collide_with_shooter_frames", -1)
end

-- Creates the shots of a result of caster.evaluate(). They fly away from x, y in this direction.
function caster.shoot(result, shooter, x, y, angle, seed)
    local count = #result.shots
    for i, shot in ipairs(result.shots) do
        local config = shot.config or result.config
        SetRandomSeed(seed + i * 13, i)
        local spread = math.max(0, config.spread_degrees) * (Random(0, 1000) / 1000 - 0.5)
        if count > 1 then
            -- Next to each other, like the patterns of the game.
            spread = spread + config.pattern_degrees * (2 * (i - 1) / (count - 1) - 1)
        end
        local shot_angle = angle + math.rad(spread)
        local entity = EntityLoad(shot.file, x, y)
        change_projectile(entity, config)
        local target_x, target_y = x + math.cos(shot_angle) * 100, y + math.sin(shot_angle) * 100
        GameShootProjectile(shooter, x, y, target_x, target_y, entity)
    end
end

return caster
