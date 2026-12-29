-- Wands get better when somebody picks them up for the first time.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")

local wands = {}

-- Stays with the wand, even when somebody else picks it up later.
local MARKER = "ew_roguelite_wand"

local MAX_WANDS = 4

function wands.has_marker(entity, name)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == name then
            return true
        end
    end
    return false
end

function wands.add_marker(entity, name)
    EntityAddComponent2(entity, "VariableStorageComponent", { name = name })
end

function wands.get_all(player)
    local found = {}
    for _, inventory in ipairs(EntityGetAllChildren(player) or {}) do
        if EntityGetName(inventory) == "inventory_quick" then
            for _, item in ipairs(EntityGetAllChildren(inventory) or {}) do
                if EZWand.IsWand(item) then
                    table.insert(found, item)
                end
            end
        end
    end
    return found
end

-- Also tells the player if there isn't any.
function wands.has_space(player)
    if #wands.get_all(player) >= MAX_WANDS then
        GamePrint("You can't carry more wands, drop one first")
        return false
    end
    return true
end

function wands.give(player, wand)
    local x, y = EntityGetTransform(player)
    EntitySetTransform(wand, x, y)
    local item = EntityGetFirstComponentIncludingDisabled(wand, "ItemComponent")
    if item ~= nil then
        ComponentSetValue2(item, "has_been_picked_by_player", true)
    end
    GamePickUpInventoryItem(player, wand, false)
    CrossCall("ew_api_force_send_inventory")
end

-- Returns false if the wand has been improved before.
function wands.improve(wand)
    if wands.has_marker(wand, MARKER) then
        return false
    end
    wands.add_marker(wand, MARKER)

    local ability = EntityGetFirstComponentIncludingDisabled(wand, "AbilityComponent")
    local function increase(field, percent)
        if percent ~= nil then
            local value = ComponentGetValue2(ability, field)
            ComponentSetValue2(ability, field, math.floor(value * (1 + percent / 100) + 0.5))
        end
    end
    increase("mana_max", ctx.proxy_opt.roguelite_mana_max)
    increase("mana", ctx.proxy_opt.roguelite_mana_max)
    increase("mana_charge_speed", ctx.proxy_opt.roguelite_mana_charge)
    local slots = ctx.proxy_opt.roguelite_wand_slots
    if slots ~= nil then
        local capacity = ComponentObjectGetValue2(ability, "gun_config", "deck_capacity")
        ComponentObjectSetValue2(ability, "gun_config", "deck_capacity", capacity + slots)
    end
    return true
end

return wands
