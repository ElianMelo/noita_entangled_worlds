-- Only wands cast the spells in their slots one after another. Melee weapons, horses and staffs of summoners do it with
-- every hit instead:
--   spells that change shots make every hit stronger, and do to whoever is hit what they do on hits of other shots
--   all other spells are cast from where somebody was hit, and use the mana of the weapon
-- actions.lua and gun.lua keep them out of normal attacks.

local caster = dofile_once("mods/quant.ew/files/system/classes/spell_caster.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local gun_parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")
local nxml = dofile_once("mods/quant.ew/files/lib/nxml.lua")
-- Has the list of all spells, `spell_lookup`.
dofile_once("mods/quant.ew/files/lib/EZWand.lua")
dofile_once("data/scripts/gun/gun_enums.lua")

local info = dofile_once("mods/quant.ew/files/system/classes/info.lua")

local rpc = net.new_rpc_namespace()

local on_hit = {}

-- In frames. Many spells take longer, it's their cast delay then.
local MIN_WAIT = 10
local MAX_WAIT = 120
-- Shots start a bit in front of whoever was hit, not behind them.
local DISTANCE = 3

local DAMAGE_FIELDS = {
    "damage_projectile_add",
    "damage_melee_add",
    "damage_electricity_add",
    "damage_fire_add",
    "damage_explosion_add",
    "damage_ice_add",
    "damage_slice_add",
    "damage_curse_add",
    "damage_drill_add",
}

-- wand -> frame when its spells can be cast again
local ready = {}

---- What is in the slots

function on_hit.changes_shots(id)
    local spell = spell_lookup[id]
    return spell == nil or spell.type == ACTION_TYPE_MODIFIER or spell.type == ACTION_TYPE_PASSIVE
end

local changes_shots = on_hit.changes_shots

-- Parts and elements are done by melee.lua.
local function is_built_in(id)
    return fitting.is_core(id) or info.get_summon(id) ~= nil or string.sub(id, 1, 3) == "EW_"
end

-- Returns the spells in the slots of a weapon, in their order: `id`, `uses` for those that run out, and the `item`.
function on_hit.get_spells(wand)
    local spells = {}
    for _, card in ipairs(fitting.get_cards(wand)) do
        if not is_built_in(card.id) then
            local uses = ComponentGetValue2(card.item, "uses_remaining")
            table.insert(spells, { id = card.id, uses = uses, item = card.item, slot = card.slot })
        end
    end
    table.sort(spells, function(a, b)
        return a.slot < b.slot
    end)
    return spells
end

local function has_castable(spells)
    for _, spell in ipairs(spells) do
        if not changes_shots(spell.id) then
            return true
        end
    end
    return false
end

---- Spells that change shots

local files = {}

-- Returns what the game does to whoever is hit by a shot that has this file.
local function get_hit_effects(file)
    if files[file] == nil then
        files[file] = {}
        local ok, entity = pcall(nxml.parse_file, file)
        if ok and entity ~= nil then
            for effect in entity:each_of("HitEffectComponent") do
                table.insert(files[file], effect.attr)
            end
        end
    end
    return files[file]
end

-- "ID,ID" -> what they change together
local bonuses = {}

-- Returns what the spells of a weapon add to its hits: `damage`, how much of that is `explosion_damage`, `crit` chance,
-- game `effects` and `hit_effects`.
function on_hit.get_bonus(spells, shooter)
    local ids = {}
    for _, spell in ipairs(spells) do
        if changes_shots(spell.id) then
            table.insert(ids, spell.id)
        end
    end
    local key = table.concat(ids, ",")
    if bonuses[key] == nil then
        local bonus = { damage = 0, explosion_damage = 0, crit = 0, effects = {}, hit_effects = {} }
        local modifiers = {}
        for _, id in ipairs(ids) do
            table.insert(modifiers, { id = id })
        end
        if #modifiers > 0 then
            local config = caster.evaluate(modifiers, shooter, 10000, 0).config
            for _, field in ipairs(DAMAGE_FIELDS) do
                bonus.damage = bonus.damage + math.max(0, config[field] or 0)
            end
            bonus.explosion_damage = math.max(0, config.damage_explosion_add or 0)
            bonus.crit = config.damage_critical_chance or 0
            for file in string.gmatch(config.game_effect_entities or "", "[^,]+") do
                table.insert(bonus.effects, file)
            end
            for file in string.gmatch(config.extra_entities or "", "[^,]+") do
                for _, effect in ipairs(get_hit_effects(file)) do
                    table.insert(bonus.hit_effects, effect)
                end
            end
        end
        bonuses[key] = bonus
    end
    return bonuses[key]
end

-- These spells were made for wands, weapons that hit often would get too much from them. Same for guns.
function on_hit.weaken(damage, weapon_damage)
    return damage * math.min(1, weapon_damage / gun_parts.FULL_BONUS_DAMAGE)
end

local function has_child(entity, file)
    for _, child in ipairs(EntityGetAllChildren(entity) or {}) do
        if EntityGetFilename(child) == file then
            return true
        end
    end
    return false
end

local function load_effect(target, file)
    -- Hits come much faster than shots, the effects shouldn't pile up.
    if not has_child(target, file) then
        LoadGameEffectEntityTo(target, file)
    end
end

function on_hit.add_child(target, file, shooter)
    if has_child(target, file) then
        return
    end
    local x, y = EntityGetTransform(target)
    local child = EntityLoad(file, x, y)
    EntityAddComponent2(child, "VariableStorageComponent", { name = "projectile_who_shot", value_int = shooter })
    EntityAddChild(target, child)
end

local function is_condition_met(target, effect)
    for _, name in ipairs({ "condition_effect", "condition_status" }) do
        local condition = effect[name]
        if condition ~= nil and condition ~= "NONE" and GameGetGameEffectCount(target, condition) == 0 then
            return false
        end
    end
    return true
end

-- Does what these spells do to whoever is hit. Returns how much more damage the hit does and the additional chance of a
-- critical hit. Every game does this for all hits, they agree on what is in a weapon.
function on_hit.apply(bonus, target, shooter)
    local multiplier, crit = 1, 0
    for _, file in ipairs(bonus.effects) do
        load_effect(target, file)
    end
    for _, effect in ipairs(bonus.hit_effects) do
        if is_condition_met(target, effect) then
            local kind, file = effect.effect_hit or "", effect.value_string or ""
            if kind == "CRITICAL_HIT_BOOST" then
                crit = crit + (tonumber(effect.value) or 0)
            elseif kind == "DAMAGE_BOOST" then
                multiplier = multiplier * math.max(1, tonumber(effect.value) or 1)
            elseif file == "" then -- luacheck: ignore
                -- Only for the looks.
            elseif string.find(kind, "GAME_EFFECT", 1, true) then
                load_effect(target, file)
            elseif string.find(kind, "CHILD_ENTITY", 1, true) then
                on_hit.add_child(target, file, shooter)
            elseif kind == "LOAD_ENTITY" then
                EntityLoad(file, EntityGetTransform(target))
            end
        end
    end
    return multiplier, crit
end

---- All other spells

local function shoot(result, shooter, x, y, angle, frame)
    caster.shoot(result, shooter, x - math.cos(angle) * DISTANCE, y - math.sin(angle) * DISTANCE, angle, frame)
end

-- `peer_id` is who they belong to. `spells` is a list of ids and how often they can be used, one after another.
function rpc.cast(peer_id, spells, mana, x, y, angle, frame)
    local shooter = ctx.players[peer_id] and ctx.players[peer_id].entity
    if shooter == nil or not EntityGetIsAlive(shooter) then
        return
    end
    local list = {}
    for i = 1, #spells, 2 do
        table.insert(list, { id = spells[i], uses = spells[i + 1] })
    end
    shoot(caster.evaluate(list, shooter, mana, frame), shooter, x, y, angle, frame)
end

-- Casts spells of a player where somebody was hit. Returns the same as caster.evaluate(), or nil if nothing happens.
-- The others are told, so they don't have to know what is in the weapon at this moment. Only one game can call this.
function on_hit.cast(player_data, spells, mana, x, y, angle)
    if not has_castable(spells) then
        return
    end
    local frame = GameGetFrameNum()
    local shooter = player_data.entity
    local result = caster.evaluate(spells, shooter, mana, frame)
    if #result.shots == 0 then
        return
    end
    local message = {}
    for _, spell in ipairs(spells) do
        table.insert(message, spell.id)
        table.insert(message, spell.uses or -1)
    end
    rpc.cast(player_data.peer_id, message, mana, x, y, angle, frame)
    shoot(result, shooter, x, y, angle, frame)
    return result
end

function on_hit.get_wait(result)
    return math.max(MIN_WAIT, math.min(MAX_WAIT, result.config.fire_rate_wait or 0))
end

function on_hit.use_up(spell)
    if spell.uses > 0 and not on_hit.is_unlimited(spell.id) then
        ComponentSetValue2(spell.item, "uses_remaining", spell.uses - 1)
    end
end

function on_hit.is_unlimited(id)
    local world_state = EntityGetFirstComponentIncludingDisabled(GameGetWorldStateEntity(), "WorldStateComponent")
    if world_state == nil or not ComponentGetValue2(world_state, "perk_infinite_spells") then
        return false
    end
    for _, action in ipairs(actions) do
        if action.id == id then
            return not action.never_unlimited
        end
    end
    return true
end

-- Has to be called for every hit with a weapon. Only the game of the player who holds it does something.
function on_hit.trigger(shooter, wand, x, y, angle)
    local frame = GameGetFrameNum()
    if shooter ~= ctx.my_player.entity or frame < (ready[wand] or 0) or not EntityGetIsAlive(wand) then
        return
    end
    local ability = EntityGetFirstComponentIncludingDisabled(wand, "AbilityComponent")
    local spells = on_hit.get_spells(wand)
    local result = on_hit.cast(ctx.my_player, spells, ComponentGetValue2(ability, "mana"), x, y, angle)
    if result == nil then
        return
    end
    ready[wand] = frame + on_hit.get_wait(result)
    ComponentSetValue2(ability, "mana", result.mana)
    for _, number in ipairs(result.used) do
        local spell = spells[number]
        if not changes_shots(spell.id) then
            on_hit.use_up(spell)
        end
    end
end

return on_hit
