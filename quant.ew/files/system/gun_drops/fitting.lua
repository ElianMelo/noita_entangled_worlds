-- Puts elements, attachments and shots into guns. All of them are spells, so they are synced and saved like the ones
-- in any other wand.
-- The first slot is for the element and the last one for the shot, as spells only change what comes after them.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local fitting = {}

-- A bit longer than a frame, so clicks of the last one don't shoot either.
local BLOCK_FRAMES = 10
local ELEMENT_SLOT = 0
local MARKER = "ew_customizable_gun"

function fitting.is_customizable(entity)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == MARKER then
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

local function remove_card(card)
    -- It's only killed at the end of the frame.
    EntityRemoveFromParent(card)
    EntityKill(card)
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
-- them, and the total amount of `slots` that attachments can use.
function fitting.inspect(gun)
    local wand = EZWand(gun)
    local state = { attachments = {}, points = 0, free_slots = {}, slots = 0 }
    local is_used = {}
    for _, card in ipairs((wand:GetSpells())) do
        local slot = card.inventory_x
        is_used[slot] = true
        local attachment = parts.get_attachment(card.action_id)
        if attachment ~= nil then
            state.attachments[attachment.category] = { info = attachment, card = card.entity_id, slot = slot }
            state.points = state.points + attachment.points
        elseif parts.is_shot(card.action_id) then
            state.shot = { id = card.action_id, card = card.entity_id, slot = slot }
            state.has_magazine = parts.get_shot(card.action_id).magazine ~= nil
        end
    end
    for slot = ELEMENT_SLOT + 1, wand.capacity - 1 do
        if not is_used[slot] then
            table.insert(state.free_slots, slot)
        end
    end
    state.slots = math.max(0, wand.capacity - 2)
    return state
end

-- Whoever holds the gun has to notice that it's different.
local function refresh(gun)
    local inventory = EntityGetFirstComponentIncludingDisabled(EntityGetRootEntity(gun), "Inventory2Component")
    if inventory ~= nil then
        ComponentSetValue2(inventory, "mForceRefresh", true)
        ComponentSetValue2(inventory, "mActualActiveItem", 0)
    end
end

function fitting.remove(gun, category)
    local installed = fitting.inspect(gun).attachments[category]
    if installed ~= nil then
        remove_card(installed.card)
        refresh(gun)
    end
end

-- Replaces the attachment of the same category. Returns nil if it can be installed, or what is missing.
function fitting.get_problem(state, attachment)
    local installed = state.attachments[attachment.category]
    local points = state.points + attachment.points - (installed and installed.info.points or 0)
    if points > parts.POINTS then
        return "points", points - parts.POINTS
    end
    if installed == nil and #state.free_slots == 0 then
        return "slots"
    end
end

function fitting.install(gun, attachment)
    local state = fitting.inspect(gun)
    if fitting.get_problem(state, attachment) ~= nil then
        return false
    end
    local slots = state.free_slots
    local installed = state.attachments[attachment.category]
    if installed ~= nil then
        remove_card(installed.card)
        table.insert(slots, installed.slot)
    end
    if state.shot ~= nil then
        -- The shot is added again after the attachment, so it stays the last one no matter how the order is decided.
        remove_card(state.shot.card)
        table.insert(slots, state.shot.slot)
    end
    table.sort(slots)
    fitting.add_card(gun, attachment.id, slots[1])
    if state.shot ~= nil then
        fitting.add_card(gun, state.shot.id, slots[#slots])
    end
    refresh(gun)
    return true
end

return fitting
