-- Enemies with guns sometimes drop them on death. The guns are wands with a single spell that can't be taken out.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")

local dir = "mods/quant.ew/files/system/gun_drops/"

ModLuaFileAppend("data/scripts/gun/gun_actions.lua", dir .. "actions.lua")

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

local pending = {}

function module.get_gun_of(file)
    local folder, enemy = string.match(file or "", "^data/entities/animals/(.-)([^/]+)%.xml$")
    if enemy == nil or folder == "illusions/" then
        return
    end
    return GUN_BY_ENEMY[enemy]
end

-- Everyone sees the enemy die, but only its owner makes the drop. It's synced to others like any other item.
local function is_mine(entity)
    -- Enemies that were killed far away get killed again for those who come there later.
    if EntityHasTag(entity, "ew_no_enemy_sync") then
        return false
    end
    for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == "ew_gid_lid" then
            return ComponentGetValue2(var, "value_bool")
        end
    end
    return false
end

-- Called by entity_sync_helper, while the entity is still there.
function module.enemy_died(entity, x, y, file)
    local gun = module.get_gun_of(file)
    if gun == nil or not is_mine(entity) then
        return
    end
    SetRandomSeed(x + GameGetFrameNum(), y + entity)
    if Random(1, 100) <= (ctx.proxy_opt.gun_drop_chance or 30) then
        table.insert(pending, { gun, x, y })
    end
end

function module.spawn_gun(gun, x, y)
    local info = GUNS[gun]
    local wand = EZWand(EntityLoad(dir .. "gun.xml", x, y - 4))
    wand:SetProperties(info.props)
    wand:SetSprite(dir .. gun .. "_sprite.xml", 4, 3, info.tip_x, -0.5)
    wand:SetName(info.name, true)
    wand:AddSpells(info.action)
    wand:SetFrozen(false, true)
end

function module.on_world_update()
    local guns = pending
    pending = {}
    for _, drop in ipairs(guns) do
        module.spawn_gun(drop[1], drop[2], drop[3])
    end
end

return module
