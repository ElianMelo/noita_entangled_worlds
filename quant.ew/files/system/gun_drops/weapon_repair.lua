-- What guns, melee weapons, horses and staffs do is a spell in their last slot, without it they are only empty wands.
-- Perks of the game don't know that: one halves the slots of a wand and throws out what doesn't fit anymore, another
-- one adds slots behind the last one. This keeps the weapons together, and repairs those that lost their spell before.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local info = dofile_once("mods/quant.ew/files/system/classes/info.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")
local gun_parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")

local dir = "mods/quant.ew/files/system/classes/"

local weapon_repair = {}

-- Something else might change the same weapon again and again.
local WAIT = 300

-- weapon -> frame when it can be repaired again
local repaired = {}

-- Pictures of weapons -> the spell they need
local spells = {}
for _, element in ipairs({ false, unpack(gun_parts.ELEMENTS) }) do
    for _, weapon in ipairs(info.WEAPONS) do
        spells[info.get_image(weapon.file, element or nil)] = weapon.id
    end
    for _, horse in ipairs(info.HORSES) do
        spells[info.get_horse_image(horse, element or nil)] = horse.id
    end
    for _, form in ipairs(info.FORMS) do
        spells[info.get_form_image(form, element or nil)] = form.id
    end
end
for _, summon in ipairs(info.SUMMONS) do
    spells[dir .. "staff_" .. summon.file .. "_sprite.xml"] = summon.id
end

local function get_ability(wand)
    return EntityGetFirstComponentIncludingDisabled(wand, "AbilityComponent")
end

-- Returns nil if this is a normal wand.
local function get_lost_spell(wand)
    local image = ComponentGetValue2(get_ability(wand), "sprite_file") or ""
    -- Guns have a picture for every skin.
    local gun = string.match(image, "/gun_drops/skins/(%l+)_") or string.match(image, "/gun_drops/(%l+)_sprite%.xml$")
    if gun ~= nil then
        local id = "EW_GUN_" .. string.upper(gun)
        return gun_parts.get_shot(id) and id
    end
    return spells[image]
end

local function get_cards(wand)
    local cards = {}
    for _, card in ipairs(fitting.get_cards(wand)) do
        -- These don't use any slots.
        if not ComponentGetValue2(card.item, "permanently_attached") then
            table.insert(cards, card)
        end
    end
    table.sort(cards, function(a, b)
        return a.slot < b.slot
    end)
    return cards
end

local function is_staff(id)
    return info.get_summon(id) ~= nil
end

-- Returns the spell that decides what the weapon does.
local function get_main_card(wand)
    local main = fitting.get_core(wand)
    for _, card in ipairs(get_cards(wand)) do
        if is_staff(card.id) then
            main = card
        end
    end
    return main
end

-- One slot is for what the weapon does, and another one for the element of weapons that can have one.
local function get_reserved(wand)
    return fitting.get_kit(wand) ~= nil and 2 or 1
end

local function set_capacity(wand, capacity)
    local ability = get_ability(wand)
    -- Spells that are always cast count here too.
    local all = ComponentObjectGetValue2(ability, "gun_config", "deck_capacity")
    ComponentObjectSetValue2(ability, "gun_config", "deck_capacity", all - EZWand(wand).capacity + capacity)
end

-- Elements, parts and the spell of the weapon always stay in it, there will be enough slots for them. Other spells that
-- don't fit appear at this position.
local function arrange(wand, main_id, capacity, x, y)
    local main = get_main_card(wand)
    local _, kit = fitting.get_core(wand)
    local kept, loose = {}, {}
    for _, card in ipairs(get_cards(wand)) do
        local is_part = gun_parts.get_element(card.id) ~= nil or (kit ~= nil and kit.get_attachment(card.id) ~= nil)
        if main == nil or card.entity ~= main.entity then
            table.insert(is_part and kept or loose, card)
        end
    end
    capacity = math.max(capacity, #kept + 1, get_reserved(wand))
    while #loose > capacity - 1 - #kept do
        fitting.take_out(table.remove(loose), x, y)
    end

    set_capacity(wand, capacity)
    local slot = 0
    for _, card in ipairs(get_cards(wand)) do
        if main == nil or card.entity ~= main.entity then
            ComponentSetValue2(card.item, "inventory_slot", slot, 0)
            slot = slot + 1
        end
    end
    -- It's added again, so that it's the last one no matter how the order is decided.
    if main ~= nil then
        fitting.remove_card(main.entity)
    end
    fitting.add_card(wand, main_id, capacity - 1)
    fitting.refresh(wand)
end

-- Returns how many slots this weapon has, or nil if it's a normal wand.
function weapon_repair.get_slots(wand)
    if wand ~= nil and wand ~= 0 and get_ability(wand) ~= nil and get_main_card(wand) ~= nil then
        return EZWand(wand).capacity
    end
end

-- Only slots for parts and other spells are halved. `before` is how many slots there were.
function weapon_repair.halve_slots(wand, before)
    local main, reserved = get_main_card(wand), get_reserved(wand)
    local free = math.max(0, before - reserved)
    local x, y = EntityGetTransform(EntityGetRootEntity(wand))
    arrange(wand, main.id, reserved + math.min(free, math.max(1, math.floor(free / 2))), x, y - 8)
end

-- Has to be called after slots were added to wands of this player: the new ones are in front of the last one.
function weapon_repair.use_new_slots(player)
    local x, y = EntityGetTransform(player)
    for _, wand in ipairs(wands.get_all(player)) do
        local main = get_main_card(wand)
        if main ~= nil then
            arrange(wand, main.id, EZWand(wand).capacity, x, y - 8)
        end
    end
end

-- Returns if something was wrong with this weapon.
function weapon_repair.check(wand, x, y)
    local frame = GameGetFrameNum()
    if frame < (repaired[wand] or 0) then
        return false
    end
    local main, capacity = get_main_card(wand), EZWand(wand).capacity
    if main ~= nil and main.slot < capacity then
        return false
    end
    local id = main ~= nil and main.id or get_lost_spell(wand)
    if id == nil then
        return false
    end
    repaired[wand] = frame + WAIT
    arrange(wand, id, capacity, x, y)
    return true
end

util.add_cross_call("ew_get_weapon_slots", weapon_repair.get_slots)
util.add_cross_call("ew_halve_weapon_slots", weapon_repair.halve_slots)
util.add_cross_call("ew_use_new_weapon_slots", weapon_repair.use_new_slots)

return weapon_repair
