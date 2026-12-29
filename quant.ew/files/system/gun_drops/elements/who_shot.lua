-- Returns the player that has caused this entity. The game remembers it for effects of bullets, and melee.lua for hits
-- of warriors.
local function get_who_shot(entity)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == "projectile_who_shot" then
            local shooter = ComponentGetValue2(var, "value_int")
            if shooter ~= 0 and EntityGetIsAlive(shooter) then
                return shooter
            end
        end
    end
    return 0
end

return get_who_shot
