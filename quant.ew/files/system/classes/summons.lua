-- Creatures of summoners. The game of the summoner creates them, then they are synced like all other creatures. Whoever
-- owns one of them keeps it close to its summoner.

local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local stages = dofile_once("mods/quant.ew/files/core/stages.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local on_hit = dofile_once(dir .. "on_hit.lua")

dofile_once(dir .. "outlines.lua").add_to_summons()

local rpc = net.new_rpc_namespace()

local summons = {}

local TAG = "ew_summon"
local OWNER_VAR = "ew_summoner"
-- What else was in the staff, as "ID:uses,ID:uses". Every hit of the creature casts it.
local SPELLS_VAR = "ew_on_hit_spells"
-- Enemies this close to a creature tell when it hits them.
local WATCH_RADIUS = 300
local WATCHER = "ew_summon_watcher"
local CRIT_MULTIPLIER = 5

local UPDATE_INTERVAL = 10
-- They walk around by themselves while they are closer than this to their summoner, in pixels.
local MAX_DISTANCE = 260

local NUMBER = "ew_summon_number"

local by_orb = {}
for _, summon in ipairs(info.SUMMONS) do
    by_orb[info.get_orb_file(summon)] = summon
end

local pending = {}
-- creature -> `mana`, `frame` when that was right, and the frame when its spells are `ready` again
local casters = {}

local function get_var(entity, name)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == name then
            return var
        end
    end
end

-- `value_string` is the peer id of the summoner, `value_int` counts their creatures, `value_float` is what it costs.
local function get_owner_var(entity)
    return get_var(entity, OWNER_VAR)
end

local function show_effect(x, y)
    EntityLoad("data/entities/particles/teleportation_source.xml", x, y)
end

local function dismiss(entity)
    show_effect(EntityGetTransform(entity))
    EntityKill(entity)
end

-- Creatures of the player with this number and older ones leave.
rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.dismiss(number)
    for _, entity in ipairs(EntityGetWithTag(TAG) or {}) do
        local var = get_owner_var(entity)
        if
            var ~= nil
            and util.do_i_own(entity)
            and ComponentGetValue2(var, "value_string") == ctx.rpc_peer_id
            and ComponentGetValue2(var, "value_int") <= number
        then
            dismiss(entity)
        end
    end
end

local function make_space(points)
    local mine = {}
    for _, entity in ipairs(EntityGetWithTag(TAG) or {}) do
        local var = get_owner_var(entity)
        if var ~= nil and ComponentGetValue2(var, "value_string") == ctx.my_id then
            table.insert(mine, {
                number = ComponentGetValue2(var, "value_int"),
                points = ComponentGetValue2(var, "value_float"),
            })
        end
    end
    table.sort(mine, function(a, b)
        return a.number > b.number
    end)
    for _, creature in ipairs(mine) do
        points = points + creature.points
        if points > info.SUMMON_POINTS then
            rpc.dismiss(creature.number)
            return
        end
    end
end

local function increase(component, fields, multiplier)
    for _, field in ipairs(fields) do
        ComponentSetValue2(component, field, ComponentGetValue2(component, field) * multiplier)
    end
end

---- Spells that hits of creatures cast

local function read_spells(creature)
    local var = get_var(creature, SPELLS_VAR)
    local spells = {}
    for id, uses in string.gmatch(var and ComponentGetValue2(var, "value_string") or "", "([^,:]+):(%-?%d+)") do
        table.insert(spells, { id = id, uses = tonumber(uses) })
    end
    return spells, var
end

local function write_spells(var, spells)
    local texts = {}
    for _, spell in ipairs(spells) do
        table.insert(texts, spell.id .. ":" .. spell.uses)
    end
    ComponentSetValue2(var, "value_string", table.concat(texts, ","))
end

-- Spells that run out can be cast once by every creature, that's one use of the one in the staff.
local function give_spells(creature, staff)
    local spells = {}
    for _, spell in ipairs(staff and on_hit.get_spells(staff) or {}) do
        local is_limited = spell.uses >= 0 and not on_hit.changes_shots(spell.id) and not on_hit.is_unlimited(spell.id)
        if not is_limited then
            table.insert(spells, { id = spell.id, uses = -1 })
        elseif spell.uses > 0 then
            on_hit.use_up(spell)
            table.insert(spells, { id = spell.id, uses = 1 })
        end
    end
    local _, var = read_spells(creature)
    write_spells(var, spells)
end

local function cast_spells(creature, summoner, target)
    local spells, var = read_spells(creature)
    local frame = GameGetFrameNum()
    local multiplier = item_level.get_multiplier(item_level.get(creature), info.STAFF_DAMAGE_GROWTH)
    local max = info.SUMMON_MANA * multiplier
    local state = casters[creature] or { mana = max, frame = frame, ready = 0 }
    casters[creature] = state
    if frame < state.ready then
        return
    end
    state.mana = math.min(max, state.mana + (frame - state.frame) * info.SUMMON_MANA_CHARGE * multiplier / 60)
    state.frame = frame
    local x, y = EntityGetTransform(creature)
    local target_x, target_y = EntityGetTransform(target)
    local angle = math.atan2(target_y - y, target_x - x)
    local result = on_hit.cast(summoner, spells, state.mana, target_x, target_y - 3, angle)
    if result == nil then
        return
    end
    state.mana = result.mana
    state.ready = frame + on_hit.get_wait(result)
    local was_used_up = false
    for _, number in ipairs(result.used) do
        if spells[number].uses > 0 then
            spells[number].uses = 0
            was_used_up = true
        end
    end
    if was_used_up then
        local left = {}
        for _, spell in ipairs(spells) do
            if spell.uses ~= 0 then
                table.insert(left, spell)
            end
        end
        write_spells(var, left)
    end
end

-- Called by summons/watcher.lua whenever a creature hurts someone. Bites are only seen by the game that the creature
-- belongs to, shots by everyone.
util.add_cross_call("ew_summon_hit", function(target, creature, damage, is_fatal)
    local summoner = summons.get_summoner(creature)
    if summoner == nil or not EntityGetIsAlive(summoner.entity) then
        return
    end
    local spells = read_spells(creature)
    if #spells == 0 then
        return
    end
    if not is_fatal then
        local bonus = on_hit.get_bonus(spells, summoner.entity)
        local multiplier, crit = on_hit.apply(bonus, target, summoner.entity)
        local x, y = EntityGetTransform(target)
        local total = (damage + on_hit.weaken(bonus.damage + bonus.explosion_damage, damage)) * multiplier
        SetRandomSeed(GameGetFrameNum() + target, x + y * 7)
        if Random(1, 100) <= bonus.crit + crit then
            total = total * CRIT_MULTIPLIER
            EntityLoad(dir .. "spark.xml", x, y - 3)
        end
        -- The creature has already done its part.
        if total > damage then
            local who, amount = summoner.entity, total - damage
            EntityInflictDamage(target, amount, "DAMAGE_PROJECTILE", "summon", "NORMAL", 0, 0, who, x, y, 0)
        end
    end
    if util.do_i_own(creature) then
        cast_spells(creature, summoner, target)
    end
end)

local function watch_enemies(creature)
    if #read_spells(creature) == 0 then
        return
    end
    local x, y = EntityGetTransform(creature)
    for _, entity in ipairs(EntityGetInRadiusWithTag(x, y, WATCH_RADIUS, "hittable") or {}) do
        local can_be_hurt = EntityGetFirstComponent(entity, "DamageModelComponent") ~= nil
        local is_watched = EntityGetFirstComponentIncludingDisabled(entity, "LuaComponent", WATCHER) ~= nil
        if can_be_hurt and not is_watched and not EntityHasTag(entity, "ew_peer") and not summons.is_summon(entity) then
            EntityAddComponent2(entity, "LuaComponent", {
                _tags = WATCHER,
                script_damage_received = dir .. "summons/watcher.lua",
                execute_every_n_frame = -1,
            })
        end
    end
end

---- Creatures

local function spawn(summon)
    local x, y = EntityGetTransform(ctx.my_player.entity)
    if x == nil then
        return
    end
    make_space(summon.points)

    local number = (tonumber(GlobalsGetValue(NUMBER, "0")) or 0) + 1
    GlobalsSetValue(NUMBER, tostring(number))
    local creature = EntityLoad(info.get_creature_file(summon), x, y - 4)
    local var = get_owner_var(creature)
    ComponentSetValue2(var, "value_string", ctx.my_id)
    ComponentSetValue2(var, "value_int", number)
    ComponentSetValue2(var, "value_float", summon.points)

    -- Creatures are as good as the staff. Everyone has to know it, as every game calculates the damage of their shots.
    local staff = player_fns.get_active_held_item(ctx.my_player.entity)
    give_spells(creature, staff)
    local level = item_level.get(staff)
    item_level.set(creature, level)
    local stage = stages.get(x, y)
    local hp, max_hp = util.get_ent_health(creature)
    local health = (1 + info.SUMMON_HEALTH_GROWTH * stage)
        * item_level.get_multiplier(level, info.STAFF_HEALTH_GROWTH)
    util.set_ent_health(creature, { hp * health, max_hp * health })
    -- Damage of their shots is changed when they shoot.
    local ai = EntityGetFirstComponentIncludingDisabled(creature, "AnimalAIComponent")
    if ai ~= nil then
        increase(
            ai,
            { "attack_melee_damage_min", "attack_melee_damage_max", "attack_dash_damage" },
            (1 + info.SUMMON_GROWTH * stage) * item_level.get_multiplier(level, info.STAFF_DAMAGE_GROWTH)
        )
    end
    show_effect(x, y - 4)
end

function summons.is_summon(entity)
    return EntityHasTag(entity, TAG)
end

-- Returns the data of the player that a creature belongs to, or nil if it isn't one of these.
function summons.get_summoner(entity)
    local var = summons.is_summon(entity) and get_owner_var(entity)
    return var and ctx.players[ComponentGetValue2(var, "value_string")] or nil
end

-- Has to be called for every projectile of the local player.
function summons.on_shot(file)
    if by_orb[file] ~= nil then
        table.insert(pending, by_orb[file])
    end
end

local function follow(entity)
    local var = get_owner_var(entity)
    if var == nil or ComponentGetValue2(var, "value_string") == "" then
        return
    end
    local summoner = ctx.players[ComponentGetValue2(var, "value_string")]
    if summoner == nil or summoner.dc then
        dismiss(entity)
        return
    end
    if not EntityGetIsAlive(summoner.entity) or (summoner.status ~= nil and not summoner.status.is_alive) then
        return
    end
    local x, y = EntityGetTransform(entity)
    local summoner_x, summoner_y = EntityGetTransform(summoner.entity)
    if (x - summoner_x) ^ 2 + (y - summoner_y) ^ 2 > MAX_DISTANCE * MAX_DISTANCE then
        show_effect(x, y)
        EntitySetTransform(entity, summoner_x, summoner_y - 4)
        show_effect(summoner_x, summoner_y - 4)
    end
    local ai = EntityGetFirstComponentIncludingDisabled(entity, "AnimalAIComponent")
    if ai ~= nil then
        ComponentSetValue2(ai, "mHomePosition", summoner_x, summoner_y)
    end
end

function summons.update()
    local new = pending
    pending = {}
    for _, summon in ipairs(new) do
        spawn(summon)
    end
    if GameGetFrameNum() % UPDATE_INTERVAL ~= 3 then
        return
    end
    for _, entity in ipairs(EntityGetWithTag(TAG) or {}) do
        watch_enemies(entity)
        if util.do_i_own(entity) then
            follow(entity)
        end
    end
    for creature, _ in pairs(casters) do
        if not EntityGetIsAlive(creature) then
            casters[creature] = nil
        end
    end
end

return summons
