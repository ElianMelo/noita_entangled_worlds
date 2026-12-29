-- Takes a part of the max health of whoever this is on.
local get_who_shot = dofile_once("mods/quant.ew/files/system/gun_drops/elements/who_shot.lua")

local PART = 0.02
local MIN_DAMAGE = 0.05
-- For bosses.
local MAX_DAMAGE = 0.4

local effect = GetUpdatedEntityID()
local enemy = EntityGetRootEntity(effect)
local damage_model = EntityGetFirstComponent(enemy, "DamageModelComponent")
if enemy ~= effect and damage_model ~= nil then
    local damage = ComponentGetValue2(damage_model, "max_hp") * PART
    damage = math.min(MAX_DAMAGE, math.max(MIN_DAMAGE, damage))
    EntityInflictDamage(enemy, damage, "DAMAGE_CURSE", "void", "DISINTEGRATED", 0, 0, get_who_shot(effect))
end
