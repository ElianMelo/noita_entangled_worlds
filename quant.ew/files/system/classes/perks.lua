-- Added to the game's perk.lua. Everyone only gets perks that are useful for their class, and more of the ones that
-- were made for it.
local info = dofile_once("mods/quant.ew/files/system/classes/info.lua")

local orig_perk_get_spawn_order = perk_get_spawn_order

-- Returns for every perk that isn't for everyone if this class can have it.
local function get_class_perks(class)
    local is_for_class = {}
    for id, perks in pairs(info.PERKS) do
        for _, perk in ipairs(perks) do
            is_for_class[perk] = is_for_class[perk] or id == class
        end
    end
    return is_for_class
end

-- The same perks, but the ones that were picked up already are still there.
local function get_all_perks(ignore_these)
    local orig_GlobalsGetValue = GlobalsGetValue
    GlobalsGetValue = function(name, default)
        if string.match(name, "_PICKUP_COUNT$") then
            return "0"
        end
        return orig_GlobalsGetValue(name, default)
    end
    local perks = orig_perk_get_spawn_order(ignore_these)
    GlobalsGetValue = orig_GlobalsGetValue
    return perks
end

function perk_get_spawn_order(ignore_these)
    local perks = orig_perk_get_spawn_order(ignore_these)
    local class = GlobalsGetValue("ew_class", "")
    if class == "" then
        return perks
    end

    -- The order can't change when a perk is picked up, so it's decided with all of them. Used ones are "".
    local all = get_all_perks(ignore_these)
    local is_for_class = get_class_perks(class)
    local own, common = {}, {}
    for i, perk in ipairs(all) do
        if is_for_class[perk] == true then
            table.insert(own, perks[i])
        elseif is_for_class[perk] == nil then
            table.insert(common, perks[i])
        end
    end
    local result = {}
    for i = 1, math.max(#own, #common) do
        table.insert(result, own[i])
        table.insert(result, common[i])
    end
    return result
end
