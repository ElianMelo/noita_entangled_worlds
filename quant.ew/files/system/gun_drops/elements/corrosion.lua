-- Whoever this is on takes more damage from everything. It's undone by corrosion_end.lua.
local MORE_DAMAGE = 1.3
local TYPES = { "projectile", "slice", "melee", "explosion", "drill", "electricity", "ice", "fire", "physics_hit" }

local effect = GetUpdatedEntityID()
local enemy = EntityGetRootEntity(effect)
local damage_model = EntityGetFirstComponent(enemy, "DamageModelComponent")
if enemy ~= effect and damage_model ~= nil and not EntityHasTag(effect, "ew_corroding") then
    EntityAddTag(effect, "ew_corroding")
    for _, damage_type in ipairs(TYPES) do
        local multiplier = ComponentObjectGetValue2(damage_model, "damage_multipliers", damage_type)
        ComponentObjectSetValue2(damage_model, "damage_multipliers", damage_type, multiplier * MORE_DAMAGE)
    end
end
