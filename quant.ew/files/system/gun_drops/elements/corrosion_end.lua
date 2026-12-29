local MORE_DAMAGE = 1.3
local TYPES = { "projectile", "slice", "melee", "explosion", "drill", "electricity", "ice", "fire", "physics_hit" }

local effect = GetUpdatedEntityID()
local enemy = EntityGetRootEntity(effect)
local damage_model = EntityGetFirstComponent(enemy, "DamageModelComponent")
if enemy ~= effect and damage_model ~= nil and EntityHasTag(effect, "ew_corroding") then
    for _, damage_type in ipairs(TYPES) do
        local multiplier = ComponentObjectGetValue2(damage_model, "damage_multipliers", damage_type)
        ComponentObjectSetValue2(damage_model, "damage_multipliers", damage_type, multiplier / MORE_DAMAGE)
    end
end
