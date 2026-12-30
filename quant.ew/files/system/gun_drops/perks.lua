-- Added to the game's perk_list.lua. Weapons are wands with their most important spell in the last slot, perks that
-- change the number of slots would break them. See weapon_repair.lua.

local function patch(id, change)
    for _, perk in ipairs(perk_list) do
        if perk.id == id then
            local orig_func = perk.func
            perk.func = function(entity_perk_item, entity_who_picked, ...)
                change(orig_func, entity_perk_item, entity_who_picked, ...)
            end
        end
    end
end

-- Halves the slots of the wand in the hand, and throws out the last spells.
patch("EXTRA_MANA", function(orig_func, entity_perk_item, entity_who_picked, ...)
    local wand = find_the_wand_held(entity_who_picked)
    local slots = CrossCall("ew_get_weapon_slots", wand)
    if slots == nil then
        orig_func(entity_perk_item, entity_who_picked, ...)
        return
    end
    -- It can still change everything else, but doesn't find any spells.
    local orig_EntityGetAllChildren = EntityGetAllChildren
    EntityGetAllChildren = function(entity, ...)
        if entity == wand then
            return nil
        end
        return orig_EntityGetAllChildren(entity, ...)
    end
    orig_func(entity_perk_item, entity_who_picked, ...)
    EntityGetAllChildren = orig_EntityGetAllChildren
    CrossCall("ew_halve_weapon_slots", wand, slots)
end)

patch("EXTRA_SLOTS", function(orig_func, entity_perk_item, entity_who_picked, ...)
    orig_func(entity_perk_item, entity_who_picked, ...)
    CrossCall("ew_use_new_weapon_slots", entity_who_picked)
end)
