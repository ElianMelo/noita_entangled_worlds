-- Staffs of druids can only be improved with levels in the shop. There are no parts for them, what makes a difference
-- are the spells in their slots: every hit of the animal casts them. Same functions as horse_parts.lua.

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local part_kit = dofile_once(dir .. "part_kit.lua")

local druid_parts = {
    -- The hint is "Press B to buy ...".
    THING = "more damage and health for the animal of your staff",
    CLASS = "druid",
    POINTS = 0,
    CATEGORIES = {},
    ATTACHMENTS = {},
}

function druid_parts.is_core(action_id)
    return info.get_form(action_id) ~= nil
end

function druid_parts.get_damage(core_id)
    return info.get_form(core_id).damage
end

return part_kit.finish(druid_parts, "EW_DRUID_PART_", dir .. "forms/part_icons/", {})
