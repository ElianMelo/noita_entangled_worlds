-- Puts elements, attachments and shots into guns, and parts into melee weapons. All of them are spells, so they are
-- synced and saved like the ones in any other wand.
-- The first slot is for the element and the last one for the core: the shot of a gun or the attack of a melee weapon.
-- Spells only change what comes after them.
--
-- What can be put into a weapon is its kit: parts.lua for guns, classes/melee_parts.lua for melee weapons,
-- classes/horse_parts.lua for horses, and classes/druid_parts.lua for staffs of druids.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local gun_kit = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")
local melee_kit = dofile_once("mods/quant.ew/files/system/classes/melee_parts.lua")
local horse_kit = dofile_once("mods/quant.ew/files/system/classes/horse_parts.lua")
local druid_kit = dofile_once("mods/quant.ew/files/system/classes/druid_parts.lua")

local fitting = {}

-- A bit longer than a frame, so clicks of the last one don't shoot either.
local BLOCK_FRAMES = 10
local ELEMENT_SLOT = 0
-- For the element and the core, nothing else can use them.
fitting.RESERVED_SLOTS = 2
local MARKER = "ew_customizable_gun"

local KITS = { gun_kit, melee_kit, horse_kit, druid_kit }

-- All spells that are in a wand.
function fitting.get_cards(wand)
    local cards = {}
    for _, card in ipairs(EntityGetAllChildren(wand) or {}) do
        local action = EntityGetFirstComponentIncludingDisabled(card, "ItemActionComponent")
        local item = EntityGetFirstComponentIncludingDisabled(card, "ItemComponent")
        if action ~= nil and item ~= nil then
            table.insert(cards, {
                entity = card,
                item = item,
                id = ComponentGetValue2(action, "action_id"),
                slot = (ComponentGetValue2(item, "inventory_slot")),
            })
        end
    end
    return cards
end

-- Returns the spell that decides what the weapon does, and the kit it belongs to. There is nothing for normal wands.
function fitting.get_core(wand)
    local core, core_kit
    for _, card in ipairs(fitting.get_cards(wand)) do
        for _, kit in ipairs(KITS) do
            if kit.is_core(card.id) and (core == nil or card.slot > core.slot) then
                core, core_kit = card, kit
            end
        end
    end
    return core, core_kit
end

local function has_marker(entity)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == MARKER then
            return true
        end
    end
    return false
end

-- Returns nil if nothing can be put into it.
function fitting.get_kit(entity)
    local _, kit = fitting.get_core(entity)
    if kit == gun_kit and not has_marker(entity) then
        return
    end
    return kit
end

function fitting.is_core(action_id)
    for _, kit in ipairs(KITS) do
        if kit.is_core(action_id) then
            return true
        end
    end
    return false
end

-- Has to be called on every frame when the gun shouldn't shoot.
function fitting.block_shots(gun, frames)
    local ability = EntityGetFirstComponentIncludingDisabled(gun, "AbilityComponent")
    local until_frame = GameGetFrameNum() + (frames or BLOCK_FRAMES)
    for _, field in ipairs({ "mNextFrameUsable", "mReloadNextFrameUsable" }) do
        if ComponentGetValue2(ability, field) < until_frame then
            ComponentSetValue2(ability, field, until_frame)
        end
    end
end

-- Also used for weapons of classes. The spell can't be taken out of the wand by hand.
function fitting.add_card(gun, action_id, slot)
    local card = CreateItemActionEntity(action_id)
    EntityAddChild(gun, card)
    EntitySetComponentsWithTagEnabled(card, "enabled_in_world", false)
    local item = EntityGetFirstComponentIncludingDisabled(card, "ItemComponent")
    ComponentSetValue2(item, "inventory_slot", slot, 0)
    ComponentSetValue2(item, "is_frozen", true)
end

function fitting.remove_card(card)
    -- It's only killed at the end of the frame.
    EntityRemoveFromParent(card)
    EntityKill(card)
end

-- Puts a spell on the ground.
function fitting.take_out(card, x, y)
    local spell = CreateItemActionEntity(card.id, x, y)
    local item = EntityGetFirstComponentIncludingDisabled(spell, "ItemComponent")
    ComponentSetValue2(item, "uses_remaining", ComponentGetValue2(card.item, "uses_remaining"))
    fitting.remove_card(card.entity)
end

-- The gun can't have any spells in it yet. `element_id` is nil for regular shots.
function fitting.assemble(gun, slots, shot_id, element_id)
    EntityAddComponent2(gun, "VariableStorageComponent", { name = MARKER })
    EZWand(gun).capacity = slots
    if element_id ~= nil then
        fitting.add_card(gun, element_id, ELEMENT_SLOT)
    end
    fitting.add_card(gun, shot_id, slots - 1)
end

-- Returns what is in the gun: `attachments` by category, how many `points` they are worth, `free_slots` for more of
-- them, the total amount of `slots` that attachments can use, its `core` and its `kit`.
function fitting.inspect(gun)
    local core, kit = fitting.get_core(gun)
    local capacity = EZWand(gun).capacity
    local state = { attachments = {}, points = 0, free_slots = {}, slots = math.max(0, capacity - fitting.RESERVED_SLOTS) }
    state.core, state.kit = core, kit
    if kit == nil then
        return state
    end
    local is_used = {}
    for _, card in ipairs(fitting.get_cards(gun)) do
        is_used[card.slot] = true
        local attachment = kit.get_attachment(card.id)
        if attachment ~= nil then
            state.attachments[attachment.category] = { info = attachment, card = card.entity, slot = card.slot }
            state.points = state.points + attachment.points
        end
    end
    for slot = ELEMENT_SLOT + 1, capacity - 1 do
        if not is_used[slot] then
            table.insert(state.free_slots, slot)
        end
    end
    return state
end

-- Whoever holds the gun has to notice that it's different.
function fitting.refresh(gun)
    local inventory = EntityGetFirstComponentIncludingDisabled(EntityGetRootEntity(gun), "Inventory2Component")
    if inventory ~= nil then
        ComponentSetValue2(inventory, "mForceRefresh", true)
        ComponentSetValue2(inventory, "mActualActiveItem", 0)
    end
end

-- Makes space for one more part or spell. Returns false if the weapon has all slots already.
function fitting.add_slot(gun)
    local core = fitting.get_core(gun)
    local wand = EZWand(gun)
    local slots = wand.capacity
    if core == nil or slots >= item_level.MAX_SLOTS then
        return false
    end
    wand.capacity = slots + 1
    -- Has to be the last one, same as in `fitting.install`.
    fitting.remove_card(core.entity)
    fitting.add_card(gun, core.id, slots)
    fitting.refresh(gun)
    return true
end

function fitting.remove(gun, category)
    local installed = fitting.inspect(gun).attachments[category]
    if installed ~= nil then
        fitting.remove_card(installed.card)
        fitting.refresh(gun)
    end
end

-- Replaces the attachment of the same category. Returns nil if it can be installed, or what is missing.
function fitting.get_problem(state, attachment)
    local installed = state.attachments[attachment.category]
    local points = state.points + attachment.points - (installed and installed.info.points or 0)
    if points > state.kit.POINTS then
        return "points", points - state.kit.POINTS
    end
    if installed == nil and #state.free_slots == 0 then
        return "slots"
    end
end

function fitting.install(gun, attachment)
    local state = fitting.inspect(gun)
    if state.kit == nil or fitting.get_problem(state, attachment) ~= nil then
        return false
    end
    local slots = state.free_slots
    local installed = state.attachments[attachment.category]
    if installed ~= nil then
        fitting.remove_card(installed.card)
        table.insert(slots, installed.slot)
    end
    -- The core is added again after the attachment, so it stays the last one no matter how the order is decided.
    fitting.remove_card(state.core.entity)
    table.insert(slots, state.core.slot)
    table.sort(slots)
    fitting.add_card(gun, attachment.id, slots[1])
    fitting.add_card(gun, state.core.id, slots[#slots])
    fitting.refresh(gun)
    return true
end

return fitting
