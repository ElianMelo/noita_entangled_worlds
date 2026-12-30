-- Attacks of the bosses. Every player's game runs this, but only the one that owns the boss attacks. The others get
-- its shots and creatures like those of all other enemies.

local util = dofile_once("mods/quant.ew/files/resource/util_min.lua")
local bosses = dofile_once("mods/quant.ew/files/system/boss_arenas/bosses.lua")
local places = dofile_once("mods/quant.ew/files/system/boss_arenas/places.lua")

-- They get faster when they have less health than this.
local RAGE_HEALTH = 0.4
local RAGE_SPEED = 1.5
-- Shots appear this far from the middle of the boss.
local SHOT_DISTANCE = 14
local INTERVAL = 10

local entity = GetUpdatedEntityID()

local function get_arena()
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == "ew_arena_boss" then
            return ComponentGetValue2(var, "value_int")
        end
    end
end

-- Some of the game's creatures do something special when they are hurt or die, it's too much for a boss.
local function remove_scripts()
    for _, lua in ipairs(EntityGetComponentIncludingDisabled(entity, "LuaComponent") or {}) do
        for _, field in ipairs({ "script_death", "script_damage_received" }) do
            if string.find(ComponentGetValue2(lua, field) or "", "^data/scripts/animals/") then
                EntityRemoveComponent(entity, lua)
                break
            end
        end
    end
end

local function find_target(x, y)
    local closest, closest_distance, target_x, target_y
    for _, player in ipairs(EntityGetInRadiusWithTag(x, y, places.WIDTH, "ew_peer") or {}) do
        local px, py = EntityGetTransform(player)
        local distance = (px - x) ^ 2 + (py - y) ^ 2
        if not EntityHasTag(player, "ew_notplayer") and (closest == nil or distance < closest_distance) then
            closest, closest_distance, target_x, target_y = player, distance, px, py - 3
        end
    end
    return target_x, target_y
end

local function shoot(file, x, y, angle)
    local dx, dy = math.cos(angle), math.sin(angle)
    local shot_x, shot_y = x + dx * SHOT_DISTANCE, y + dy * SHOT_DISTANCE
    local projectile = EntityLoad(file, shot_x, shot_y)
    GameShootProjectile(entity, shot_x, shot_y, shot_x + dx * 100, shot_y + dy * 100, projectile)
end

local function attack(shot, x, y, target_x, target_y)
    if shot.kind == "ring" then
        local offset = Random(0, 359)
        for i = 1, shot.count do
            shoot(shot.projectile, x, y, math.rad(offset + i * 360 / shot.count))
        end
        return
    end
    local angle = math.atan2(target_y - y, target_x - x)
    for i = 1, shot.count do
        shoot(shot.projectile, x, y, angle + math.rad((i - (shot.count + 1) / 2) * shot.spread))
    end
end

local function call_minions(minions, arena, x, y)
    local called = GetValueInteger("called", 0)
    -- The boss is one of them. There can be others outside of the arena.
    local alive = -1
    for _, enemy in ipairs(EntityGetInRadiusWithTag(x, y, places.WIDTH, "enemy") or {}) do
        local enemy_x, enemy_y = EntityGetTransform(enemy)
        if places.get_arena_at(enemy_x, enemy_y) == arena then
            alive = alive + 1
        end
    end
    local count = math.min(minions.count, minions.limit - alive, minions.total - called)
    local center_x, center_y = places.get_center(arena)
    for _ = 1, count do
        local minion_x = center_x + Random(-places.WIDTH / 2 + places.WALL + 30, places.WIDTH / 2 - places.WALL - 30)
        local minion_y = center_y - places.HEIGHT / 2 + places.WALL + 24
        local file = minions.files[Random(1, #minions.files)]
        EntityLoad("data/entities/animals/" .. file .. ".xml", minion_x, minion_y)
        EntityLoad("data/entities/particles/teleportation_target.xml", minion_x, minion_y)
    end
    SetValueInteger("called", called + math.max(0, count))
end

local function update()
    if GetValueInteger("started", 0) == 0 then
        SetValueInteger("started", 1)
        remove_scripts()
    end
    local arena = get_arena()
    local boss = bosses[arena]
    if boss == nil or not util.do_i_own(entity) then
        return
    end

    local x, y = EntityGetTransform(entity)
    if places.get_arena_at(x, y, -places.WALL / 2) ~= arena then
        EntitySetTransform(entity, places.get_center(arena))
        return
    end
    local target_x, target_y = find_target(x, y)
    if target_x == nil then
        return
    end

    SetRandomSeed(GameGetFrameNum(), x + y * 3)
    local damage_model = EntityGetFirstComponentIncludingDisabled(entity, "DamageModelComponent")
    local health = ComponentGetValue2(damage_model, "hp") / math.max(0.01, ComponentGetValue2(damage_model, "max_hp"))
    local speed = health < RAGE_HEALTH and RAGE_SPEED or 1
    -- Time of the fight, it goes faster when the boss is angry.
    local before = GetValueNumber("time", 0)
    local time = before + INTERVAL * speed
    SetValueNumber("time", time)
    local function is_time(every)
        return math.floor(time / every) > math.floor(before / every)
    end
    for _, shot in ipairs(boss.shots) do
        if is_time(shot.every) then
            attack(shot, x, y, target_x, target_y)
        end
    end
    if is_time(boss.minions.every) then
        call_minions(boss.minions, arena, x, y)
    end
end

update()
