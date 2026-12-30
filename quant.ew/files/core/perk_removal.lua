-- Takes one perk away from a player again. The game itself can only remove all perks at once, and it resets things to
-- default values then, so everything that classes, upgrades and other perks did to them would be lost too.
--
-- What is here is the opposite of the functions in data/scripts/perks/perk_list.lua. Every perk can be removed, the user
-- asked for that. What some gave only once stays: better wands, items and other perks. Perks of the whole team are only
-- removed for this player, teammates keep theirs.

local perk_removal = {}

local MISC = "data/entities/misc/perks/"
local SCRIPTS = "data/scripts/perks/"

local SCRIPT_FIELDS = { "script_source_file", "script_damage_received", "script_wand_fired" }
local SPEED = { "run_velocity", "velocity_min_x", "velocity_max_x" }
local DROPPED = "ew_dropped_perk_"

-- Values of players without perks.
local GRAVITY, MAX_GRAVITY = 350, 588
local SWIMMING = {
    swim_idle_buoyancy_coeff = { 1.2, 0.6, 2 },
    swim_up_buoyancy_coeff = { 0.9, 0.2, 2 },
    swim_down_buoyancy_coeff = { 0.7, 0.2, 2 },
    swim_drag = { 0.95, 1.2, 1.01 },
    swim_extra_horizontal_drag = { 0.9, 1.2, 1.01 },
}
local ICE = ",data/entities/misc/crack_ice.xml"
-- Max health of players that the game gives back to whoever loses Glass Cannon, and the least that can be left.
local USUAL_MAX_HP = 4
local MIN_MAX_HP = 0.4

local BLOOD = {
    BLEED_SLIME = { "slime", "purple" },
    BLEED_OIL = { "oil", "oil" },
    BLEED_GAS = { "acid_gas", "green" },
}
local RAT_PERKS = { "REVENGE_RATS", "PLAGUE_RATS", "VOMIT_RATS" }

local function get_global(name, default)
    return tonumber(GlobalsGetValue(name, tostring(default))) or default
end

local function get_component(entity, name)
    return EntityGetFirstComponentIncludingDisabled(entity, name)
end

local function change_meta(component, fields, change)
    for _, field in ipairs(fields) do
        local value = tonumber(ComponentGetMetaCustom(component, field))
        if value ~= nil then
            ComponentSetMetaCustom(component, field, change(value))
        end
    end
end

local function change_speed(entity, factor)
    local platforming = get_component(entity, "CharacterPlatformingComponent")
    if platforming ~= nil then
        change_meta(platforming, SPEED, function(value)
            return value * factor
        end)
    end
end

local function change_multiplier(entity, damage_type, factor)
    local damage_model = get_component(entity, "DamageModelComponent")
    if damage_model ~= nil then
        local value = tonumber(ComponentObjectGetValue2(damage_model, "damage_multipliers", damage_type))
        ComponentObjectSetValue2(damage_model, "damage_multipliers", damage_type, value * factor)
    end
end

-- The newest ones are removed first. Returns how many there were.
local function remove_children(entity, file, amount)
    local children = EntityGetAllChildren(entity) or {}
    local removed = 0
    for i = #children, 1, -1 do
        if removed < amount and EntityGetFilename(children[i]) == file then
            -- Legs that are gone would still carry the player.
            local walker = get_component(children[i], "IKLimbWalkerComponent")
            if walker ~= nil then
                ComponentSetValue2(walker, "affect_flying", false)
            end
            EntityRemoveFromParent(children[i])
            EntityKill(children[i])
            removed = removed + 1
        end
    end
    return removed
end

-- `what` is the script or the modifier of shots that the perk added to the player.
local function remove_component(entity, what)
    for _, component in ipairs(EntityGetComponentIncludingDisabled(entity, "ShotEffectComponent") or {}) do
        if ComponentGetValue2(component, "extra_modifier") == what then
            EntityRemoveComponent(entity, component)
            return
        end
    end
    for _, component in ipairs(EntityGetComponentIncludingDisabled(entity, "LuaComponent") or {}) do
        for _, field in ipairs(SCRIPT_FIELDS) do
            if ComponentGetValue2(component, field) == what then
                EntityRemoveComponent(entity, component)
                return
            end
        end
    end
end

local function remove_effect(entity, effect)
    for _, child in ipairs(EntityGetAllChildren(entity) or {}) do
        if EntityHasTag(child, "perk_entity") then
            for _, component in ipairs(EntityGetComponentIncludingDisabled(child, "GameEffectComponent") or {}) do
                local is_endless = ComponentGetValue2(component, "frames") < 0
                if is_endless and ComponentGetValue2(component, "effect") == effect then
                    -- That's how the game ends effects too.
                    ComponentSetValue2(component, "frames", 1)
                    return
                end
            end
        end
    end
    local component = GameGetGameEffect(entity, effect)
    if component ~= nil and component ~= 0 then
        ComponentSetValue2(component, "frames", 1)
    end
end

-- Returns lists of the icons that the game shows for perks: { child, component, name }.
function perk_removal.get_icons(entity)
    local icons = {}
    for _, child in ipairs(EntityGetAllChildren(entity) or {}) do
        local component = get_component(child, "UIIconComponent")
        if component ~= nil then
            local name = ComponentGetValue2(component, "name")
            -- Other icons don't have the tag, but neither does this perk.
            if EntityHasTag(child, "perk_entity") or name == "$perk_respawn" then
                table.insert(icons, { child = child, component = component, name = name })
            end
        end
    end
    return icons
end

local function remove_icon(entity, name)
    for _, icon in ipairs(perk_removal.get_icons(entity)) do
        if icon.name == name then
            -- It's only killed at the end of the frame, and there can be more to remove until then.
            EntityRemoveFromParent(icon.child)
            EntityKill(icon.child)
            return
        end
    end
end

local function get_world_state()
    return get_component(GameGetWorldStateEntity(), "WorldStateComponent")
end

local function update_gravity(entity, counts)
    local platforming = get_component(entity, "CharacterPlatformingComponent")
    if platforming ~= nil then
        local gravity = math.min(MAX_GRAVITY, GRAVITY * 1.4 ^ (counts.FASTER_LEVITATION or 0))
        ComponentSetValue2(platforming, "pixel_gravity", gravity * 0.75 ^ (counts.BLEED_GAS or 0))
    end
end

local function update_swimming(entity, counts)
    local platforming = get_component(entity, "CharacterPlatformingComponent")
    if platforming == nil then
        return
    end
    for field, values in pairs(SWIMMING) do
        local value = values[1]
        for _ = 1, (counts.BREATH_UNDERWATER or 0) + (counts.SPEED_DIVER or 0) do
            value = math.min(value * values[2], values[3])
        end
        ComponentSetValue2(platforming, field, value)
    end
end

local function update_blood(entity, counts)
    local damage_model = get_component(entity, "DamageModelComponent")
    if damage_model == nil then
        return
    end
    local material, color = "blood", nil
    for perk, blood in pairs(BLOOD) do
        if (counts[perk] or 0) > 0 then
            material, color = blood[1], blood[2]
        end
    end
    ComponentSetValue2(damage_model, "blood_material", material)
    ComponentSetValue2(damage_model, "blood_spray_material", material)
    ComponentSetValue2(damage_model, "blood_multiplier", color and 3 or 1)
    local path = "data/particles/bloodsplatters/bloodsplatter_"
    local directional = color and path .. "directional_" .. color .. "_$[1-3].xml" or ""
    ComponentSetValue2(damage_model, "blood_sprite_directional", directional)
    ComponentSetValue2(damage_model, "blood_sprite_large", color and path .. color .. "_$[1-3].xml" or "")
end

-- Players who have three perks of a kind look different and get a small bonus. This takes one step back, `undo` is
-- called when they lose it. All players count together in the game, so it's only done if this one really has it.
local function lower_level(name, undo)
    local level = get_global(name, 0)
    if level > 0 then
        GlobalsSetValue(name, tostring(level - 1))
    end
    if level == 3 then
        undo()
    end
end

local function lower_event(name)
    GlobalsSetValue(name .. "_PERK_TOTAL_COUNT", tostring(math.max(0, get_global(name .. "_PERK_TOTAL_COUNT", 0) - 1)))
end

local function lower_rattiness(entity)
    lower_event("RAT")
    lower_level("PLAYER_RATTINESS_LEVEL", function()
        if remove_children(entity, "data/entities/verlet_chains/tail/verlet_tail.xml", 1) > 0 then
            change_speed(entity, 1 / 1.15)
        end
    end)
end

local function is_enabled(entity, component_name, tag)
    local component = EntityGetFirstComponentIncludingDisabled(entity, component_name, tag)
    return component ~= nil and ComponentGetIsEnabled(component)
end

local function lower_funginess(entity)
    lower_level("PLAYER_FUNGAL_LEVEL", function()
        if is_enabled(entity, "SpriteComponent", "player_hat") then
            EntitySetComponentsWithTagEnabled(entity, "player_hat", false)
            EntitySetComponentsWithTagEnabled(entity, "player_hat2_shadow", true)
            change_multiplier(entity, "explosion", 1 / 0.9)
        end
    end)
end

local function lower_ghostness(entity)
    lower_level("PLAYER_GHOSTNESS_LEVEL", function()
        if remove_children(entity, MISC .. "ghostly_ghost.xml", 1) > 0 then
            remove_children(entity, MISC .. "tiny_ghost_extra.xml", 1)
            local data = get_component(entity, "CharacterDataComponent")
            ComponentSetValue2(data, "fly_recharge_spd", ComponentGetValue2(data, "fly_recharge_spd") / 1.15)
        end
    end)
end

local function lower_lukkiness(entity)
    lower_level("PLAYER_LUKKINESS_LEVEL", function()
        if is_enabled(entity, "SpriteComponent", "lukki_enable") then
            EntitySetComponentsWithTagEnabled(entity, "lukki_enable", false)
            local sprite = EntityGetFirstComponentIncludingDisabled(entity, "SpriteComponent", "lukki_disable")
            if sprite ~= nil then
                ComponentSetValue2(sprite, "alpha", 1)
            end
            change_speed(entity, 1 / 1.1)
        end
    end)
end

-- Perks with this only count once, no matter how many of them the player has.
local function lower_status(entity, left, flag, event, lower)
    lower_event(event)
    if left == 0 and GameHasFlagRun(flag) then
        GameRemoveFlagRun(flag)
        lower(entity)
    end
end

local function update_rats(counts)
    for _, perk in ipairs(RAT_PERKS) do
        if (counts[perk] or 0) > 0 then
            return
        end
    end
    local world_state = get_world_state()
    if world_state ~= nil then
        ComponentSetValue2(world_state, "perk_rats_player_friendly", false)
    end
end

local function change_halo(amount)
    return function(entity)
        add_halo_level(entity, amount)
    end
end

local function change_world_state(field, change)
    local world_state = get_world_state()
    if world_state ~= nil then
        ComponentSetValue2(world_state, field, change(ComponentGetValue2(world_state, field)))
    end
end

local function undo_world_state(field)
    return function()
        change_world_state(field, function()
            return false
        end)
    end
end

-- How enemies get along with each other and with players.
local function undo_relations(amount, halo)
    return function(entity)
        change_world_state("global_genome_relations_modifier", function(value)
            return value - amount
        end)
        add_halo_level(entity, halo)
    end
end

local function undo_unlimited_spells(entity)
    undo_world_state("perk_infinite_spells")()
    -- The game does the same: spells get their limited uses back.
    GameRegenItemActionsInPlayer(entity)
    local inventory = get_component(entity, "Inventory2Component")
    if inventory ~= nil then
        ComponentSetValue2(inventory, "mActualActiveItem", 0)
    end
end

-- By how much the perk changed max health, append/perks_common.lua of perk_patches saves it. It's nil for perks that
-- were taken before that was saved.
local function get_max_hp_change(perk_id, number)
    return tonumber(GlobalsGetValue(perk_removal.get_max_hp_name(perk_id, number), ""))
end

function perk_removal.get_max_hp_name(perk_id, number)
    return "ew_max_hp_change_" .. perk_id .. "_" .. number
end

local function set_max_hp(entity, value)
    local damage_model = get_component(entity, "DamageModelComponent")
    local max_hp = math.max(MIN_MAX_HP, value)
    ComponentSetValue2(damage_model, "max_hp", max_hp)
    ComponentSetValue2(damage_model, "hp", math.min(max_hp, ComponentGetValue2(damage_model, "hp")))
end

local function undo_extra_hp(entity, left, counts)
    -- Teammates tell how much health they have.
    if entity ~= ctx.my_player.entity then
        return
    end
    if ctx.proxy_opt.game_mode == "shared_health" then
        -- It gave half of the part of max health that belongs to one player.
        local part = 0.5 / math.max(1, get_global("ew_player_count", 1))
        CrossCall("ew_perks_modify_max_hp", 1 - 0.5 / (1 + part))
        return
    end
    local _, max_hp, has_hp = util.get_ent_health(entity)
    if not has_hp then
        return
    end
    local change = get_max_hp_change("EXTRA_HP", left + 1)
    if (counts.GLASS_CANNON or 0) > 0 then
        -- There is less when they lose that one.
        local glass_change = get_max_hp_change("GLASS_CANNON", 1)
        if change ~= nil and glass_change ~= nil then
            GlobalsSetValue(perk_removal.get_max_hp_name("GLASS_CANNON", 1), tostring(glass_change + change))
        end
        return
    end
    set_max_hp(entity, max_hp - (change or max_hp / 3))
end

local function undo_glass_cannon(entity, left)
    -- With shared health it doesn't change any.
    if left > 0 or ctx.proxy_opt.game_mode == "shared_health" then
        return
    end
    util.set_ent_health_cap(entity, 0)
    local _, max_hp, has_hp = util.get_ent_health(entity)
    if not has_hp or entity ~= ctx.my_player.entity then
        return
    end
    local change = get_max_hp_change("GLASS_CANNON", 1)
    set_max_hp(entity, change and max_hp - change or math.max(max_hp, USUAL_MAX_HP))
end

-- `usual` is how many there are without the perk.
local function lower_global(name, usual)
    return function()
        GlobalsSetValue(name, tostring(math.max(usual, get_global(name, usual) - 1)))
    end
end

local function undo_strong_kick(entity)
    local kick = get_component(entity, "KickComponent")
    if kick ~= nil then
        change_meta(kick, { "max_force", "player_kickforce" }, function(value)
            return value / 1.7
        end)
        change_meta(kick, { "kick_damage" }, function(value)
            return value - 2.4
        end)
        change_meta(kick, { "kick_knockback" }, function(value)
            return value - 250
        end)
        local speed = ComponentGetValue2(kick, "telekinesis_throw_speed")
        ComponentSetValue2(kick, "telekinesis_throw_speed", speed - 25)
        local entities = ComponentGetValue2(kick, "kick_entities")
        local from, to = string.find(entities, ICE, 1, true)
        if from ~= nil then
            entities = string.sub(entities, 1, from - 1) .. string.sub(entities, to + 1)
            ComponentSetValue2(kick, "kick_entities", entities)
        end
    end
    local telekinesis = get_component(entity, "TelekinesisComponent")
    if telekinesis ~= nil then
        ComponentSetValue2(telekinesis, "throw_speed", ComponentGetValue2(telekinesis, "throw_speed") - 25)
    end
end

local function undo_telekinesis(entity)
    local kick = get_component(entity, "KickComponent")
    if kick ~= nil then
        ComponentSetValue2(kick, "can_kick", true)
    end
    local telekinesis = get_component(entity, "TelekinesisComponent")
    if telekinesis ~= nil then
        EntityRemoveComponent(entity, telekinesis)
    end
    for _, tag in ipairs({ "sound_telekinesis_move", "sound_telekinesis_hold" }) do
        local sound = EntityGetFirstComponentIncludingDisabled(entity, "AudioLoopComponent", tag)
        if sound ~= nil then
            EntityRemoveComponent(entity, sound)
        end
    end
end

local function undo_vampirism(entity)
    add_halo_level(entity, 1)
    local damage_model = get_component(entity, "DamageModelComponent")
    if damage_model ~= nil then
        local max_hp = ComponentGetValue2(damage_model, "max_hp") * 25 / 0.75
        ComponentSetValue2(damage_model, "max_hp", math.floor(max_hp + 0.01) / 25)
    end
end

-- Two perks give legs. `walkers` are the files of those that carry the player, with how many of them every perk after the
-- first one adds.
local function undo_legs(other_perk, walkers, attacker)
    return function(entity, left, counts)
        lower_event("LUKKI")
        change_speed(entity, 1 / 1.25)
        if left == 0 then
            for file in pairs(walkers) do
                remove_children(entity, file, 1000)
            end
            remove_children(entity, attacker, 1000)
            -- Each of the two perks adds one of these.
            local has_other = (counts[other_perk] or 0) > 0
            remove_children(entity, MISC .. "attack_foot/limb_climb.xml", has_other and 1 or 1000)
            if not has_other then
                GameRemoveFlagRun("ATTACK_FOOT_CLIMBER")
            end
        else
            for file, amount in pairs(walkers) do
                remove_children(entity, file, amount)
            end
            remove_children(entity, attacker, 1)
            for _, child in ipairs(EntityGetAllChildren(entity) or {}) do
                local limb = walkers[EntityGetFilename(child)] and get_component(child, "IKLimbComponent")
                if limb then
                    ComponentSetValue2(limb, "length", ComponentGetValue2(limb, "length") / 1.5)
                end
            end
        end
        if left <= 1 then
            lower_lukkiness(entity)
        end
    end
end

local function undo_lukki(entity, left)
    for _, lukki in ipairs(EntityGetWithTag("perk_entity")) do
        for _, variable in ipairs(EntityGetComponentIncludingDisabled(lukki, "VariableStorageComponent") or {}) do
            local is_owner = ComponentGetValue2(variable, "name") == "owner_id"
            if is_owner and ComponentGetValue2(variable, "value_int") == entity then
                EntityKill(lukki)
                break
            end
        end
    end
    lower_status(entity, left, "player_status_lukki_minion", "LUKKI", lower_lukkiness)
end

local function undo_shield(entity)
    GlobalsSetValue("PERK_SHIELD_COUNT", tostring(math.max(0, get_global("PERK_SHIELD_COUNT", 0) - 1)))
    -- The biggest one is the last one.
    remove_children(entity, MISC .. "shield.xml", 1)
end

local function undo_attraction(entity, left)
    local range = left > 0 and get_global("PERK_ATTRACT_ITEMS_RANGE", 0) - 24 or 0
    GlobalsSetValue("PERK_ATTRACT_ITEMS_RANGE", tostring(math.max(0, range)))
    if left == 0 then
        remove_component(entity, SCRIPTS .. "attract_items.lua")
    end
end

local function undo_hearts(_, left)
    local multiplier = left > 0 and math.min(4, 2 + 0.25 * (left - 1)) or 1
    GlobalsSetValue("HEARTS_MORE_EXTRA_HP_MULTIPLIER", tostring(multiplier))
end

local function undo_potions()
    local capacity = math.floor(get_global("EXTRA_POTION_CAPACITY_LEVEL", 1000) / 1.8 + 0.9)
    GlobalsSetValue("EXTRA_POTION_CAPACITY_LEVEL", tostring(math.max(1000, capacity)))
end

local function undo_wand_ban()
    local world_state = get_world_state()
    if world_state ~= nil then
        local chance = ComponentGetValue2(world_state, "perk_hp_drop_chance")
        ComponentSetValue2(world_state, "perk_hp_drop_chance", math.max(0, chance - 20))
    end
end

local function undo_food_clock(entity)
    local ingestion = get_component(entity, "IngestionComponent")
    if ingestion ~= nil then
        ComponentSetValue2(ingestion, "ingestion_cooldown_delay_frames", 600)
        ComponentSetValue2(ingestion, "ingestion_reduce_every_n_frame", 5)
        ComponentSetValue2(ingestion, "ingestion_satiation_material_tag", "")
    end
end

local function undo_personal_laser(entity, left)
    if left == 0 then
        remove_children(entity, MISC .. "personal_laser.xml", 1)
        remove_component(entity, "slow_firing")
        return
    end
    for _, beam in ipairs(EntityGetWithTag("personal_laser")) do
        local laser = get_component(beam, "LaserEmitterComponent")
        if laser ~= nil and EntityGetRootEntity(beam) == entity then
            ComponentObjectSetValue2(laser, "laser", "damage_to_entities", 0.15 + (left - 1) * 0.025)
            ComponentObjectSetValue2(laser, "laser", "damage_to_cells", 3000 + (left - 1) * 350)
            ComponentObjectSetValue2(laser, "laser", "max_length", 54 + (left - 1) * 12)
        end
    end
end

local function undo_invisibility(entity)
    for _, sprite in ipairs(EntityGetComponent(entity, "SpriteComponent") or {}) do
        ComponentSetValue2(sprite, "alpha", 1)
    end
end

-- children: files of entities that it added to the player
-- components: scripts and modifiers of shots that it added
-- single: same, but only the first one of these perks added it
-- counted: name of the child that knows how many of these perks the player has. It's also in `single`
-- multipliers: what the damage that the player takes was multiplied by
-- undo: function for everything else, it gets the player, how many of the perk are left, and how many of every perk
-- last: same, but only when the last one of these perks is gone
local UNDO = {
    -- These only did something to wands, or gave something, at the moment they were taken.
    ALWAYS_CAST = {},
    EXTRA_MANA = {},
    EXTRA_SLOTS = {},
    FASTER_WANDS = {},
    GAMBLE = {},
    MEGA_BEAM_STONE = {},

    EXTRA_HP = { undo = undo_extra_hp },
    GLASS_CANNON = { undo = undo_glass_cannon },
    RESPAWN = { undo = change_halo(-1) },
    EXTRA_MONEY = {},
    EXTRA_MONEY_TRICK_KILL = {},
    GOLD_IS_FOREVER = { last = undo_world_state("perk_gold_is_forever") },
    TRICK_BLOOD_MONEY = { last = undo_world_state("perk_trick_kills_blood_money") },
    EXPLODING_GOLD = {
        last = function()
            GameRemoveFlagRun("exploding_gold")
        end,
    },
    GLOBAL_GORE = { undo = change_halo(1) },
    GENOME_MORE_HATRED = { undo = undo_relations(-25, 1) },
    GENOME_MORE_LOVE = { undo = undo_relations(25, -1) },
    PEACE_WITH_GODS = {
        undo = change_halo(-1),
        last = function()
            GlobalsSetValue("TEMPLE_PEACE_WITH_GODS", "0")
        end,
    },
    UNLIMITED_SPELLS = { last = undo_unlimited_spells },
    -- Wands that don't shuffle anymore stay like that.
    NO_MORE_SHUFFLE = {
        last = function()
            GlobalsSetValue("PERK_NO_MORE_SHUFFLE_WANDS", "0")
        end,
    },
    EXTRA_PERK = { undo = lower_global("TEMPLE_PERK_COUNT", 3) },
    EXTRA_SHOP_ITEM = { undo = lower_global("TEMPLE_SHOP_ITEM_COUNT", 5) },
    PERKS_LOTTERY = {
        undo = function()
            local chance = get_global("TEMPLE_PERK_DESTROY_CHANCE", 100) * 2
            GlobalsSetValue("TEMPLE_PERK_DESTROY_CHANCE", tostring(math.min(100, chance)))
        end,
    },
    MOON_RADAR = { components = { SCRIPTS .. "radar_moon.lua" } },
    MAP = { children = { MISC .. "map.xml" } },
    CRITICAL_HIT = {},
    BREATH_UNDERWATER = {
        undo = function(entity, _, counts)
            update_swimming(entity, counts)
        end,
    },
    HOVER_BOOST = {},
    FASTER_LEVITATION = {
        undo = function(entity, _, counts)
            update_gravity(entity, counts)
        end,
    },
    MOVEMENT_FASTER = {},
    SPEED_DIVER = {
        undo = function(entity, _, counts)
            update_swimming(entity, counts)
        end,
    },
    STRONG_KICK = { undo = undo_strong_kick },
    TELEKINESIS = { undo = undo_telekinesis },
    REPELLING_CAPE = {},
    EXPLODING_CORPSES = { undo = change_halo(1) },
    SAVING_GRACE = { undo = change_halo(-1) },
    INVISIBILITY = { undo = undo_invisibility },
    REMOVE_FOG_OF_WAR = {},
    LEVITATION_TRAIL = { components = { SCRIPTS .. "levitation_trail.lua" } },
    VAMPIRISM = { undo = undo_vampirism },
    HEARTS_MORE_EXTRA_HP = { undo = undo_hearts },
    LOW_HP_DAMAGE_BOOST = {},
    WORM_ATTRACTOR = {},
    RADAR_ENEMY = { components = { SCRIPTS .. "radar.lua" } },
    FOOD_CLOCK = { components = { SCRIPTS .. "food_clock.lua", "food_clock" }, undo = undo_food_clock },
    IRON_STOMACH = {},
    WAND_RADAR = { components = { SCRIPTS .. "radar_wand.lua" } },
    ITEM_RADAR = { components = { SCRIPTS .. "radar_item.lua" } },
    PROTECTION_FIRE = {},
    PROTECTION_RADIOACTIVITY = {},
    PROTECTION_EXPLOSION = {},
    PROTECTION_MELEE = {},
    PROTECTION_ELECTRICITY = {},
    TELEPORTITIS = {},
    TELEPORTITIS_DODGE = { children = { MISC .. "teleportitis_dodge.xml" } },
    STAINLESS_ARMOUR = {},
    EDIT_WANDS_EVERYWHERE = {},
    NO_WAND_EDITING = { undo = undo_wand_ban },
    WAND_EXPERIMENTER = { components = { SCRIPTS .. "wand_experimenter.lua" } },
    ADVENTURER = { components = { SCRIPTS .. "adventurer.lua" } },
    ABILITY_ACTIONS_MATERIALIZED = {},
    PROJECTILE_HOMING = {},
    PROJECTILE_HOMING_SHOOTER = { components = { "projectile_homing_shooter", "powerful_shot" } },
    FREEZE_FIELD = { children = { MISC .. "freeze_field.xml" } },
    FIRE_GAS = { children = { MISC .. "fire_gas.xml" } },
    DISSOLVE_POWDERS = { children = { MISC .. "dissolve_powders.xml" } },
    BLEED_SLIME = {
        multipliers = { projectile = 0.75 },
        undo = function(entity, _, counts)
            update_blood(entity, counts)
        end,
    },
    BLEED_OIL = {
        undo = function(entity, _, counts)
            update_blood(entity, counts)
        end,
    },
    BLEED_GAS = {
        undo = function(entity, _, counts)
            update_blood(entity, counts)
            update_gravity(entity, counts)
        end,
    },
    SHIELD = { undo = undo_shield },
    REVENGE_EXPLOSION = {
        components = { SCRIPTS .. "revenge_explosion.lua" },
        multipliers = { explosion = 0.75 },
    },
    REVENGE_TENTACLE = {
        components = { SCRIPTS .. "revenge_tentacle.lua" },
        multipliers = { projectile = 0.75 },
    },
    REVENGE_RATS = {
        components = { SCRIPTS .. "revenge_rats.lua" },
        undo = function(entity, _, counts)
            lower_rattiness(entity)
            update_rats(counts)
        end,
    },
    REVENGE_BULLET = {
        components = { SCRIPTS .. "revenge_bullet.lua" },
        multipliers = { explosion = 0.8, projectile = 0.8 },
    },
    ATTACK_FOOT = {
        undo = undo_legs(
            "LEGGY_FEET",
            { [MISC .. "attack_foot/limb_walker.xml"] = 2 },
            MISC .. "attack_foot/limb_attacker.xml"
        ),
    },
    LEGGY_FEET = {
        undo = undo_legs("ATTACK_FOOT", {
            [MISC .. "attack_leggy/leggy_limb_left.xml"] = 1,
            [MISC .. "attack_leggy/leggy_limb_right.xml"] = 1,
        }, MISC .. "attack_leggy/leggy_limb_attacker.xml"),
    },
    PLAGUE_RATS = {
        single = { SCRIPTS .. "plague_rats.lua" },
        undo = function(entity, _, counts)
            lower_rattiness(entity)
            update_rats(counts)
        end,
    },
    VOMIT_RATS = {
        children = { MISC .. "vomit_rats.xml" },
        undo = function(entity, _, counts)
            lower_rattiness(entity)
            update_rats(counts)
        end,
    },
    CORDYCEPS = {
        single = { SCRIPTS .. "cordyceps.lua" },
        undo = function(entity, left)
            lower_status(entity, left, "player_status_cordyceps", "FUNGI", lower_funginess)
        end,
    },
    MOLD = {
        children = { MISC .. "slime_fungus.xml" },
        undo = function(entity, left)
            lower_status(entity, left, "player_status_mold", "FUNGI", lower_funginess)
        end,
    },
    WORM_SMALLER_HOLES = { components = { SCRIPTS .. "worm_smaller_holes.lua" } },
    WORM_BIGGER_HOLES = { components = { SCRIPTS .. "worm_bigger_holes.lua" } },
    PROJECTILE_REPULSION = {
        single = { MISC .. "projectile_repulsion_field.xml" },
        counted = "projectile_repulsion",
        multipliers = { projectile = 1.26 },
    },
    RISKY_CRITICAL = { children = { MISC .. "risky_critical.xml" } },
    FUNGAL_DISEASE = {
        children = { MISC .. "fungal_disease.xml" },
        undo = function(entity, left)
            lower_status(entity, left, "player_status_fungal_disease", "FUNGI", lower_funginess)
        end,
    },
    PROJECTILE_SLOW_FIELD = { children = { MISC .. "projectile_slow_field.xml" } },
    PROJECTILE_REPULSION_SECTOR = {
        single = { MISC .. "projectile_repulsion_sector.xml" },
        counted = "projectile_repulsion_sector",
    },
    PROJECTILE_EATER_SECTOR = { children = { MISC .. "projectile_eater_sector.xml" } },
    ORBIT = {
        components = { SCRIPTS .. "orbit.lua" },
        multipliers = { projectile = 1.33, explosion = 1.33 },
    },
    ANGRY_GHOST = {
        children = { MISC .. "angry_ghost.xml" },
        components = { SCRIPTS .. "angry_ghost_shoot.lua" },
        undo = function(entity, left)
            lower_status(entity, left, "player_status_angry_ghost", "GHOST", lower_ghostness)
        end,
    },
    HUNGRY_GHOST = {
        children = { MISC .. "hungry_ghost.xml" },
        undo = function(entity, left)
            lower_status(entity, left, "player_status_hungry_ghost", "GHOST", lower_ghostness)
        end,
    },
    DEATH_GHOST = {
        single = { SCRIPTS .. "death_ghost.lua" },
        undo = function(entity, left)
            lower_status(entity, left, "player_status_death_ghost", "GHOST", lower_ghostness)
        end,
    },
    HOMUNCULUS = { children = { MISC .. "homunculus_spawner.xml" } },
    LUKKI_MINION = { undo = undo_lukki },
    ELECTRICITY = { children = { MISC .. "electricity.xml" } },
    ATTRACT_ITEMS = { undo = undo_attraction },
    EXTRA_KNOCKBACK = { components = { "extra_knockback" } },
    LOWER_SPREAD = { components = { "lower_spread" } },
    LOW_RECOIL = { components = { "low_recoil" } },
    BOUNCE = { components = { "bounce" } },
    FAST_PROJECTILES = { components = { "fast_projectiles" } },
    NO_MORE_KNOCKBACK = {},
    DUPLICATE_PROJECTILE = {
        components = { "duplicate_projectile" },
        multipliers = { projectile = 1.25 },
    },
    EXTRA_POTION_CAPACITY = { undo = undo_potions },
    CONTACT_DAMAGE = { children = { MISC .. "contact_damage.xml" } },
    MANA_FROM_KILLS = { single = { SCRIPTS .. "mana_from_kills.lua" } },
    ANGRY_LEVITATION = { components = { SCRIPTS .. "angry_levitation.lua" } },
    LASER_AIM = { children = { MISC .. "laser_aim.xml" }, components = { "laser_aim" } },
    PERSONAL_LASER = { undo = undo_personal_laser },
    INGEST_PROJECTILES = { components = { SCRIPTS .. "ingest_projectiles.lua" } },
}

-- Perks of other mods can only tell themselves how to undo all of them at once.
local function get_rules(perk)
    return UNDO[perk.id] or { last = perk.func_remove }
end

local function get_count_name(perk_id)
    return get_perk_picked_flag_name(perk_id) .. "_PICKUP_COUNT"
end

-- Returns how many of every perk a player really has. Some perks make the game believe that another one was taken too,
-- so that it isn't offered anymore.
function perk_removal.get_real_counts(counts)
    local real = {}
    for perk_id, count in pairs(counts) do
        real[perk_id] = count
    end
    for perk_id, count in pairs(counts) do
        local perk = get_perk_with_id(perk_list, perk_id)
        for _, other in ipairs(perk and perk.remove_other_perks or {}) do
            real[other] = math.max(0, (real[other] or 0) - count)
        end
    end
    return real
end

-- Removes one perk from the entity of a player. `counts` is how many of every perk they have after that. Perks of
-- teammates that only do something in their own game are just an icon here, `is_icon_only` is for them.
function perk_removal.remove_from(entity, perk, counts, is_icon_only)
    remove_icon(entity, perk.ui_name)
    if is_icon_only then
        return
    end
    local left = counts[perk.id] or 0
    local rules = get_rules(perk)
    for _, effect in ipairs({ perk.game_effect or false, perk.game_effect2 or false }) do
        if effect then
            remove_effect(entity, effect)
        end
    end
    if perk.particle_effect ~= nil and left == 0 then
        remove_children(entity, "data/entities/particles/perks/" .. perk.particle_effect .. ".xml", 1)
    end
    for _, file in ipairs(rules.children or {}) do
        -- All but the first one of this field are other files.
        if remove_children(entity, string.gsub(file, "%.xml$", "_noparticles.xml"), 1) == 0 then
            remove_children(entity, file, 1)
        end
    end
    for _, what in ipairs(rules.components or {}) do
        remove_component(entity, what)
    end
    if left == 0 then
        for _, what in ipairs(rules.single or {}) do
            remove_children(entity, what, 1)
            remove_component(entity, what)
        end
    elseif rules.counted ~= nil then
        set_perk_entity_pickup_count(entity, rules.counted, left)
    end
    for damage_type, multiplier in pairs(rules.multipliers or {}) do
        change_multiplier(entity, damage_type, 1 / multiplier)
    end
    if rules.undo ~= nil then
        rules.undo(entity, left, counts)
    end
    if rules.last ~= nil and left == 0 then
        rules.last(entity)
    end
end

-- Removes one perk of the local player. Returns if they had it. Teammates notice it when they get the list of perks.
function perk_removal.discard(perk_id, counts)
    dofile_once("data/scripts/perks/perk.lua")
    local perk = get_perk_with_id(perk_list, perk_id)
    counts = perk_removal.get_real_counts(counts)
    if perk == nil or (counts[perk_id] or 0) < 1 then
        return false
    end
    counts[perk_id] = counts[perk_id] - 1
    perk_removal.remove_from(ctx.my_player.entity, perk, counts, false)

    local changed = { perk_id }
    for _, other in ipairs(perk.remove_other_perks or {}) do
        table.insert(changed, other)
    end
    for _, id in ipairs(changed) do
        local left = math.max(0, get_global(get_count_name(id), 0) - 1)
        GlobalsSetValue(get_count_name(id), tostring(left))
        if left == 0 then
            GameRemoveFlagRun(get_perk_picked_flag_name(id))
        end
    end
    GlobalsSetValue(DROPPED .. perk_id, tostring(perk_removal.get_dropped(perk_id) + 1))
    return true
end

-- How many of a perk the local player has dropped in this run. Teammates still have theirs if it's one for the team, so
-- it would come back.
function perk_removal.get_dropped(perk_id)
    return get_global(DROPPED .. perk_id, 0)
end

return perk_removal
