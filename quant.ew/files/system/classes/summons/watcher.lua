-- Added to enemies near creatures of summoners. See summons.lua.
function damage_received(damage, message, responsible, is_fatal)
    if damage > 0 and responsible ~= 0 and EntityHasTag(responsible, "ew_summon") then
        CrossCall("ew_summon_hit", GetUpdatedEntityID(), responsible, damage, is_fatal)
    end
end
