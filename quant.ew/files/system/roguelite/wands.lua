-- Wands get better when somebody picks them up for the first time.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")

local wands = {}

-- Stays with the wand, even when somebody else picks it up later.
local MARKER = "ew_roguelite_wand"

-- More than these can't be carried.
wands.MAX = 4

local PICKUP_DELAY = 60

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
                -- EZWand.IsWand can't be asked about items without this.
                local ability = EntityGetFirstComponentIncludingDisabled(item, "AbilityComponent")
                if ability ~= nil and EZWand.IsWand(item) then
                    table.insert(found, item)
                end
            end
        end
    end
    return found
end

-- Puts it on the ground where the player is. Teammates can take it too.
function wands.drop(player, wand)
    local x, y = EntityGetTransform(player)
    local inventory = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
    if inventory ~= nil then
        if ComponentGetValue2(inventory, "mActiveItem") == wand then
            ComponentSetValue2(inventory, "mActiveItem", 0)
            ComponentSetValue2(inventory, "mActualActiveItem", 0)
        end
        ComponentSetValue2(inventory, "mForceRefresh", true)
    end
    EntityRemoveFromParent(wand)
    EntitySetComponentsWithTagEnabled(wand, "enabled_in_hand", false)
    EntitySetComponentsWithTagEnabled(wand, "enabled_in_inventory", false)
    EntitySetComponentsWithTagEnabled(wand, "enabled_in_world", true)
    EntitySetTransform(wand, x, y - 6, 0)
    local item = EntityGetFirstComponentIncludingDisabled(wand, "ItemComponent")
    if item ~= nil then
        ComponentSetValue2(item, "play_hover_animation", true)
        ComponentSetValue2(item, "spawn_pos", x, y - 6)
        ComponentSetValue2(item, "next_frame_pickable", GameGetFrameNum() + PICKUP_DELAY)
    end
    -- From now on it's an item in the world for everyone.
    CrossCall("ew_thrown", wand)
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
