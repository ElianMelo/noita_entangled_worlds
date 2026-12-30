-- On the local player. While they are an animal, its health is used before their own, see druid.lua.
function damage_about_to_be_received(damage, x, y, entity_thats_responsible, critical_hit_chance)
    -- The mod itself changes the health of players in the name of the world.
    if damage <= 0 or entity_thats_responsible == GameGetWorldStateEntity() then
        return damage, critical_hit_chance
    end
    local left = CrossCall("ew_druid_absorb", damage, GetDamageDetails().damage_types)
    return left or damage, critical_hit_chance
end
