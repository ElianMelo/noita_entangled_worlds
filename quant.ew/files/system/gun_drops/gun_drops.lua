-- Enemies with guns sometimes drop them on death. The guns are wands with a single spell that can't be taken out.
-- With "mage with a gun" they also have a random element, a random skin, and slots for attachments.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local dir = "mods/quant.ew/files/system/gun_drops/"

ModLuaFileAppend("data/scripts/gun/gun_actions.lua", dir .. "actions.lua")

local fitting, gunsmith
if ctx.proxy_opt.mage_with_a_gun then
    ModLuaFileAppend("data/scripts/gun/gun_actions.lua", dir .. "part_actions.lua")
    fitting = dofile_once(dir .. "fitting.lua")
    gunsmith = dofile_once(dir .. "gunsmith.lua")
end

local module = {}

local GUNS = {
    rifle = {
        name = "Hiisi rifle",
        action = "EW_GUN_RIFLE",
        tip_x = 12,
        props = { manaMax = 200, mana = 200, manaChargeSpeed = 60, castDelay = 6, rechargeTime = 8 },
    },
    shotgun = {
        name = "Hiisi shotgun",
        action = "EW_GUN_SHOTGUN",
        tip_x = 12,
        props = { manaMax = 180, mana = 180, manaChargeSpeed = 45, castDelay = 15, rechargeTime = 35 },
    },
    sniper = {
        name = "Hiisi sniper rifle",
        action = "EW_GUN_SNIPER",
        tip_x = 18,
        props = { manaMax = 240, mana = 240, manaChargeSpeed = 40, castDelay = 15, rechargeTime = 60 },
    },
}

-- Variants for other biomes have the same file names in other folders.
local GUN_BY_ENEMY = {
    scavenger_smg = "rifle",
    shotgunner = "shotgun",
    shotgunner_weak = "shotgun",
    shotgunner_hell = "shotgun",
    sniper = "sniper",
    sniper_hell = "sniper",
}

-- Same names as in scripts/make_gun_art.py. The first one is how the enemies' guns look like.
local SKINS = {
    { name = "standard" },
    { name = "camo", file = "camo" },
    { name = "winter", file = "winter" },
    { name = "metallic", file = "metallic" },
    { name = "painted", file = "painted" },
    { name = "engraved", file = "engraved" },
}

-- One for the element, one for the shot, the others are for attachments.
local MIN_SLOTS = 3
local MAX_SLOTS = 8

local pending = {}

function module.get_gun_of(file)
    local folder, enemy = string.match(file or "", "^data/entities/animals/(.-)([^/]+)%.xml$")
    if enemy == nil or folder == "illusions/" then
        return
    end
    return GUN_BY_ENEMY[enemy]
end

-- Called by entity_sync_helper, while the entity is still there.
-- Everyone sees the enemy die, but only its owner makes the drop. It's synced to others like any other item.
function module.enemy_died(entity, x, y, file)
    local gun = module.get_gun_of(file)
    if gun == nil or not util.is_my_enemy(entity) then
        return
    end
    SetRandomSeed(x + GameGetFrameNum(), y + entity)
    if Random(1, 100) <= (ctx.proxy_opt.gun_drop_chance or 30) then
        local custom
        if ctx.proxy_opt.mage_with_a_gun then
            custom = module.roll_custom()
        end
        table.insert(pending, { gun, x, y, custom })
    end
end

-- All elements and regular shots are equally likely, `element` is nil for regular ones.
function module.roll_custom()
    return {
        element = parts.ELEMENTS[Random(0, #parts.ELEMENTS)],
        skin = SKINS[Random(1, #SKINS)],
        slots = Random(MIN_SLOTS, MAX_SLOTS),
    }
end

function module.spawn_gun(gun, x, y, custom)
    local info = GUNS[gun]
    local wand = EZWand(EntityLoad(dir .. "gun.xml", x, y - 4))
    wand:SetProperties(info.props)
    local name = info.name
    local sprite = dir .. gun .. "_sprite.xml"
    if custom ~= nil then
        local element, skin = custom.element, custom.skin
        if element ~= nil then
            name = element.gun_name .. " " .. name
        end
        if skin.file ~= nil then
            name = name .. " (" .. skin.name .. ")"
            sprite = dir .. "skins/" .. gun .. "_" .. skin.file .. ".xml"
        end
        fitting.assemble(wand.entity_id, custom.slots, info.action, element and element.id)
    else
        wand:AddSpells(info.action)
        wand:SetFrozen(false, true)
    end
    wand:SetSprite(sprite, 4, 3, info.tip_x, -0.5)
    wand:SetName(name, true)
end

function module.on_world_update()
    local guns = pending
    pending = {}
    for _, drop in ipairs(guns) do
        module.spawn_gun(drop[1], drop[2], drop[3], drop[4])
    end
    if gunsmith ~= nil then
        gunsmith.update()
    end
end

return module
