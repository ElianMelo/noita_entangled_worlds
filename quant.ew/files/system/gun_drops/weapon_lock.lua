-- Guns stay what they are: only spells that change shots can be put into them. A gun that also shoots something else
-- would do it as fast as its own bullets. Melee weapons, horses and animals take everything, their hits cast it. See
-- classes/on_hit.lua.

-- Has the list of all spells, `spell_lookup`.
local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")
local weapon_repair = dofile_once("mods/quant.ew/files/system/gun_drops/weapon_repair.lua")

local weapon_lock = {}

local CHECK_INTERVAL = 12

local function is_allowed(action_id)
    local info = spell_lookup[action_id]
    -- The list can be older than elements and attachments, all of the game's spells are in it.
    return info == nil or info.type == ACTION_TYPE_MODIFIER or info.type == ACTION_TYPE_PASSIVE
end

-- Spells that don't belong in there appear at this position. Returns if there were any.
function weapon_lock.check(wand, x, y)
    local core, kit = fitting.get_core(wand)
    if core == nil then
        return false
    end
    local takes_all = kit.TAKES_ALL_SPELLS
    local was_changed = false
    for _, card in ipairs(fitting.get_cards(wand)) do
        if card.entity ~= core.entity then
            if fitting.is_core(card.id) then
                -- Shots of other guns can't be used anywhere.
                fitting.remove_card(card.entity)
                was_changed = true
            elseif not takes_all and not is_allowed(card.id) then
                fitting.take_out(card, x, y)
                was_changed = true
            end
        end
    end
    if was_changed then
        fitting.refresh(wand)
    end
    return was_changed
end

function weapon_lock.update()
    -- Nobody can shoot while the inventory is open, and it shouldn't change then.
    if GameGetFrameNum() % CHECK_INTERVAL ~= 5 or ctx.is_inventory_open or not player_fns.is_my_player_in_control() then
        return
    end
    local player = ctx.my_player.entity
    local x, y = EntityGetTransform(player)
    for _, wand in ipairs(wands.get_all(player)) do
        if weapon_repair.check(wand, x, y - 8) then
            GamePrint("Your " .. EZWand(wand):GetName() .. " works again")
            CrossCall("ew_api_force_send_inventory")
        end
        if weapon_lock.check(wand, x, y - 8) then
            GamePrint("Guns only take spells that change their shots, the others are on the ground")
            CrossCall("ew_api_force_send_inventory")
        end
    end
end

return weapon_lock
