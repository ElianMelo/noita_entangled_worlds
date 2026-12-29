-- Pulls enemies in. Whoever owns an enemy moves it, the others get its position.
local util = dofile_once("mods/quant.ew/files/resource/util_min.lua")
local get_who_shot = dofile_once("mods/quant.ew/files/system/gun_drops/elements/who_shot.lua")

local TAG = "ew_small_black_hole"
local RADIUS = 70
-- They don't get closer than this.
local MIDDLE = 6
-- Pixels per frame.
local SPEED = 1.6
local DAMAGE = 0.06
local DAMAGE_INTERVAL = 15
-- There is only one at once here, guns can hit very often.
local MIN_DISTANCE = 45

local hole = GetUpdatedEntityID()
local x, y = EntityGetTransform(hole)

local age = GetValueInteger("age", 0)
SetValueInteger("age", age + 1)
if age == 0 then
    for _, other in ipairs(EntityGetInRadiusWithTag(x, y, MIN_DISTANCE, TAG) or {}) do
        if other ~= hole then
            EntityKill(hole)
            return
        end
    end
end

for _, enemy in ipairs(EntityGetInRadiusWithTag(x, y, RADIUS, "enemy") or {}) do
    local enemy_x, enemy_y, rotation, scale_x, scale_y = EntityGetTransform(enemy)
    local dx, dy = x - enemy_x, y - enemy_y
    local distance = math.sqrt(dx * dx + dy * dy)
    local is_heavy = EntityHasTag(enemy, "boss") or EntityHasTag(enemy, "miniboss")
    if not is_heavy and distance > MIDDLE and util.do_i_own(enemy) then
        local new_x, new_y = enemy_x + dx / distance * SPEED, enemy_y + dy / distance * SPEED
        if not RaytracePlatforms(enemy_x, enemy_y, new_x, new_y) then
            EntitySetTransform(enemy, new_x, new_y, rotation, scale_x, scale_y)
        end
        local character_data = EntityGetFirstComponent(enemy, "CharacterDataComponent")
        if character_data ~= nil then
            ComponentSetValue2(character_data, "mVelocity", 0, 0)
        end
    end
    if age % DAMAGE_INTERVAL == 1 and EntityGetFirstComponent(enemy, "DamageModelComponent") ~= nil then
        EntityInflictDamage(enemy, DAMAGE, "DAMAGE_PHYSICS_HIT", "black hole", "NORMAL", 0, 0, get_who_shot(hole))
    end
end
