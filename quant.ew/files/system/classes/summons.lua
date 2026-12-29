-- Creatures of summoners. The game of the summoner creates them, then they are synced like all other creatures. Whoever
-- owns one of them keeps it close to its summoner.

local stages = dofile_once("mods/quant.ew/files/core/stages.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")

local rpc = net.new_rpc_namespace()

local summons = {}

local TAG = "ew_summon"
local OWNER_VAR = "ew_summoner"

local UPDATE_INTERVAL = 10
-- They walk around by themselves while they are closer than this to their summoner, in pixels.
local MAX_DISTANCE = 260

local NUMBER = "ew_summon_number"

local by_orb = {}
for _, summon in ipairs(info.SUMMONS) do
    by_orb[info.get_orb_file(summon)] = summon
end

local pending = {}

-- `value_string` is the peer id of the summoner, `value_int` counts their creatures, `value_float` is what it costs.
local function get_owner_var(entity)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == OWNER_VAR then
            return var
        end
    end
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

    local stage = stages.get(x, y)
    local hp, max_hp = util.get_ent_health(creature)
    local health = 1 + info.SUMMON_HEALTH_GROWTH * stage
    util.set_ent_health(creature, { hp * health, max_hp * health })
    -- Damage of their shots is changed when they shoot.
    local ai = EntityGetFirstComponentIncludingDisabled(creature, "AnimalAIComponent")
    if ai ~= nil then
        increase(
            ai,
            { "attack_melee_damage_min", "attack_melee_damage_max", "attack_dash_damage" },
            1 + info.SUMMON_GROWTH * stage
        )
    end
    show_effect(x, y - 4)
end

function summons.is_summon(entity)
    return EntityHasTag(entity, TAG)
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
        if util.do_i_own(entity) then
            follow(entity)
        end
    end
end

return summons
