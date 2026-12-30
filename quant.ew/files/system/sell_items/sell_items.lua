-- Hold a key to sell the wand, potion or item in your hand for gold.
-- Only the wallet of the local player is changed here, player_sync takes care of shared gold.

local module = {}

-- Selling can't be undone, so the key has to be held for a while.
local HOLD_FRAMES = 60
local DEFAULT_KEY = 10 -- G

-- Shops in holy mountains ask for this part of the price a spell has in gun_actions.lua, plus some more for depth.
local SHOP_PRICE_MULTIPLIER = 0.3

-- Prices of a full flask, before the multiplier. Same as in data/scripts/items/potion.lua, with some rare ones added.
local DEFAULT_MATERIAL_PRICE = 200
local MATERIAL_PRICES = {
    lava = 300,
    radioactive_liquid = 300,
    blood_cold = 300,
    acid = 400,
    gunpowder_unstable = 400,
    liquid_fire = 400,
    magic_liquid_unstable_teleportation = 500,
    magic_liquid_teleportation = 500,
    magic_liquid_polymorph = 500,
    magic_liquid_random_polymorph = 500,
    magic_liquid_unstable_polymorph = 500,
    magic_liquid_berserk = 500,
    magic_liquid_mana_regeneration = 500,
    magic_liquid_charm = 800,
    magic_liquid_invisibility = 800,
    material_confusion = 800,
    magic_liquid_movement_faster = 800,
    magic_liquid_faster_levitation = 800,
    magic_liquid_faster_levitation_and_movement = 800,
    magic_liquid_worm_attractor = 800,
    magic_liquid_protection_all = 800,
    ew_potion_jumpscare = 500,
    ew_potion_heal = 800,
    magic_liquid_hp_regeneration = 1500,
    purifying_powder = 1500,
}
local EMPTY_FLASK_PRICE = 50

-- Prices of other items, before the multiplier.
local DEFAULT_ITEM_PRICE = 400
local ITEM_PRICES_BY_TAG = {
    egg_item = 150,
    tablet = 150,
    scroll = 150,
    gourd = 150,
    broken_wand = 100,
}

local gui = GuiCreate()

local held_frames = 0
local last_item = nil
local wait_for_release = false
local was_hint_shown = false

local spell_prices

local function get_spell_price(action_id)
    if spell_prices == nil then
        spell_prices = {}
        dofile_once("data/scripts/gun/gun_actions.lua")
        for _, action in ipairs(actions or {}) do
            spell_prices[action.id] = action.price
        end
        -- The list above can be older than attachments of guns and parts of melee weapons and horses.
        for _, file in ipairs({ "gun_drops/parts.lua", "classes/melee_parts.lua", "classes/horse_parts.lua" }) do
            local kit = dofile_once("mods/quant.ew/files/system/" .. file)
            for _, attachments in pairs(kit.ATTACHMENTS) do
                for _, attachment in ipairs(attachments) do
                    spell_prices[attachment.id] = attachment.price
                end
            end
        end
    end
    return spell_prices[action_id] or 0
end

local function get_wand_price(wand, ability)
    local price = ComponentObjectGetValue2(ability, "gun_config", "deck_capacity") * 10
        + ComponentGetValue2(ability, "mana_max") * 0.2
        + ComponentGetValue2(ability, "mana_charge_speed") * 0.2
    for _, child in ipairs(EntityGetAllChildren(wand) or {}) do
        local action = EntityGetFirstComponentIncludingDisabled(child, "ItemActionComponent")
        if action ~= nil then
            price = price + get_spell_price(ComponentGetValue2(action, "action_id")) * SHOP_PRICE_MULTIPLIER
        end
    end
    return price
end

-- Returns the price and the material that takes up most of the flask, if there is any.
local function get_flask_price(flask, inventory, sucker)
    local total, value = 0, 0
    local main_material, main_amount = nil, 0
    for id, amount in pairs(ComponentGetValue2(inventory, "count_per_material_type") or {}) do
        if amount > 0 then
            total = total + amount
            value = value + amount * (MATERIAL_PRICES[CellFactory_GetName(id - 1)] or DEFAULT_MATERIAL_PRICE)
            if amount > main_amount then
                main_material, main_amount = id - 1, amount
            end
        end
    end
    local capacity = math.max(1, total, ComponentGetValue2(sucker, "barrel_size"))
    return math.max(EMPTY_FLASK_PRICE, value / capacity) * SHOP_PRICE_MULTIPLIER, main_material
end

local function get_item_price(item)
    for tag, price in pairs(ITEM_PRICES_BY_TAG) do
        if EntityHasTag(item, tag) then
            return price * SHOP_PRICE_MULTIPLIER
        end
    end
    return DEFAULT_ITEM_PRICE * SHOP_PRICE_MULTIPLIER
end

local function can_be_sold(item)
    -- Teammates can be carried around as items.
    return not EntityHasTag(item, "polymorphed_player")
        and player_fns.get_player_data_by_local_entity_id(item) == nil
        -- The run can't be finished without it.
        and not EntityHasTag(item, "this_is_sampo")
        -- Eggs made by spells, there is no limit on those.
        and EntityGetFirstComponentIncludingDisabled(item, "VariableStorageComponent", "ew_egg") == nil
end

-- Returns the name of the item, and for how much it can be sold. There is no price if it can't be.
function module.appraise(item)
    local item_comp = EntityGetFirstComponentIncludingDisabled(item, "ItemComponent")
    local name = item_comp and GameTextGetTranslatedOrNot(ComponentGetValue2(item_comp, "item_name")) or ""
    if name == "" then
        name = "item"
    end
    if not can_be_sold(item) then
        return name
    end

    local price
    local ability = EntityGetFirstComponentIncludingDisabled(item, "AbilityComponent")
    local inventory = EntityGetFirstComponentIncludingDisabled(item, "MaterialInventoryComponent")
    local sucker = EntityGetFirstComponentIncludingDisabled(item, "MaterialSuckerComponent")
    if ability ~= nil and ComponentGetValue2(ability, "use_gun_script") then
        name = "wand"
        price = get_wand_price(item, ability)
    elseif inventory ~= nil and sucker ~= nil then
        local material
        price, material = get_flask_price(item, inventory, sucker)
        name = EntityHasTag(item, "powder_stash") and "pouch" or "flask"
        if material == nil then
            name = "empty " .. name
        else
            name = name .. " of " .. GameTextGetTranslatedOrNot(CellFactory_GetUIName(material))
        end
    else
        price = get_item_price(item)
    end
    local percent = ctx.proxy_opt.sell_price_percent or 50
    return name, math.max(1, math.floor(price * percent / 100))
end

local function get_held_item()
    if not player_fns.is_my_player_in_control() then
        return
    end
    local item = player_fns.get_active_held_item(ctx.my_player.entity)
    if item ~= nil and item ~= 0 and EntityGetIsAlive(item) then
        return item
    end
end

local function sell(item, name, price)
    local player = ctx.my_player.entity
    local wallet = EntityGetFirstComponentIncludingDisabled(player, "WalletComponent")
    if wallet == nil then
        return
    end

    local inventory = EntityGetFirstComponentIncludingDisabled(item, "MaterialInventoryComponent")
    if inventory ~= nil then
        -- Otherwise contents of the flask could spill on the player.
        ComponentSetValue2(inventory, "on_death_spill", false)
        RemoveMaterialInventoryMaterial(item)
    end
    EntityKill(item)
    ComponentSetValue2(wallet, "money", ComponentGetValue2(wallet, "money") + price)
    GamePrint("Sold " .. name .. " for " .. price .. " gold")

    async(function()
        -- The item is gone only after this frame.
        wait(2)
        if ctx.my_player.entity ~= player or not EntityGetIsAlive(player) then
            return
        end
        local inventory2 = EntityGetFirstComponentIncludingDisabled(player, "Inventory2Component")
        if inventory2 ~= nil then
            ComponentSetValue2(inventory2, "mForceRefresh", true)
        end
        -- Others would keep seeing the item in our hand until we switch to another one.
        local inventory_state = player_fns.serialize_items(ctx.my_player)
        if inventory_state ~= nil then
            net.send_player_inventory(inventory_state)
        end
    end)
end

local function draw_text(text)
    local w, h = GuiGetScreenDimensions(gui)
    local text_w = GuiGetTextDimensions(gui, text)
    GuiText(gui, (w - text_w) / 2, h * 0.6, text)
end

function module.on_world_update()
    GuiStartFrame(gui)
    GuiZSet(gui, 11)

    local key = tonumber(ModSettingGet("quant.ew.rebind_sell") or DEFAULT_KEY) or DEFAULT_KEY
    if not was_hint_shown then
        was_hint_shown = true
        GamePrint("Hold " .. (key == DEFAULT_KEY and "G" or "your sell button") .. " to sell the item in your hand")
    end

    if ctx.is_texting or not InputIsKeyDown(key) then
        held_frames = 0
        last_item = nil
        wait_for_release = false
        return
    end
    local item = get_held_item()
    if wait_for_release or item == nil then
        held_frames = 0
        return
    end
    if item ~= last_item then
        last_item = item
        held_frames = 0
    end

    local name, price = module.appraise(item)
    if price == nil then
        draw_text("You can't sell this " .. name)
        return
    end
    held_frames = held_frames + 1
    if held_frames >= HOLD_FRAMES then
        -- Don't go on with the next item if the key is still held.
        wait_for_release = true
        sell(item, name, price)
        return
    end
    draw_text(
        "Selling " .. name .. " for " .. price .. " gold... " .. math.floor(held_frames / HOLD_FRAMES * 100) .. "%"
    )
end

return module
