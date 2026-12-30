-- Added to the game's gun.lua. Attacks of melee weapons, horses and staffs don't cast the spells in their other slots,
-- every hit does that instead. See on_hit.lua. Only spells that change shots are still drawn, for how they look.
local info = dofile_once("mods/quant.ew/files/system/classes/info.lua")

local function is_attack(action)
    return info.get_weapon(action.id) ~= nil or info.get_summon(action.id) ~= nil
end

-- This is called before the first shot, and whenever the weapon starts over.
local order_deck_old = order_deck
function order_deck()
    local has_attack = false
    for _, action in ipairs(deck) do
        has_attack = has_attack or is_attack(action)
    end
    if has_attack then
        local left = {}
        for _, action in ipairs(deck) do
            local changes_shots = action.type == ACTION_TYPE_MODIFIER or action.type == ACTION_TYPE_PASSIVE
            if changes_shots or is_attack(action) then
                table.insert(left, action)
            end
        end
        deck = left
    end
    order_deck_old()
end
