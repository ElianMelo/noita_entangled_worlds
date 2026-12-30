-- Enemies with guns sometimes drop them on death. The guns are wands with a single spell that can't be taken out.
-- Those that are found later are a bit better, see core/item_level.lua.
-- With classes on, enemies leave drop bags instead (classes/drops.lua), and guns out of them also have a random
-- element, a random skin, and slots for attachments. The system is always loaded then, as gunners start with a gun.

local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")
local item_level = dofile_once("mods/quant.ew/files/core/item_level.lua")
local stages = dofile_once("mods/quant.ew/files/core/stages.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

local dir = "mods/quant.ew/files/system/gun_drops/"

ModLuaFileAppend("data/scripts/gun/gun_actions.lua", dir .. "actions.lua")
ModLuaFileAppend("data/scripts/perks/perk_list.lua", dir .. "perks.lua")

local magazines = dofile_once(dir .. "magazines.lua")
local weapon_lock = dofile_once(dir .. "weapon_lock.lua")
local fitting, gunsmith
if ctx.proxy_opt.classes then
    ModLuaFileAppend("data/scripts/gun/gun_actions.lua", dir .. "part_actions.lua")
    fitting = dofile_once(dir .. "fitting.lua")
    gunsmith = dofile_once(dir .. "gunsmith.lua")
end

local module = {}

-- How they shoot is in parts.lua.
local GUNS = {
    rifle = {
        name = "Hiisi rifle",
        action = "EW_GUN_RIFLE",
        tip_x = 12,
        props = { manaMax = 200, mana = 200, manaChargeSpeed = 60 },
    },
    shotgun = {
        name = "Hiisi shotgun",
        action = "EW_GUN_SHOTGUN",
        tip_x = 12,
        props = { manaMax = 180, mana = 180, manaChargeSpeed = 45 },
    },
    sniper = {
        name = "Hiisi sniper rifle",
        action = "EW_GUN_SNIPER",
        tip_x = 18,
        props = { manaMax = 240, mana = 240, manaChargeSpeed = 40 },
    },
    pistol = {
        name = "Hiisi pistol",
        action = "EW_GUN_PISTOL",
        grip_x = 2,
        tip_x = 8,
        props = { manaMax = 150, mana = 150, manaChargeSpeed = 45 },
    },
    smg = {
        name = "Hiisi SMG",
        action = "EW_GUN_SMG",
        grip_x = 3,
        tip_x = 11,
        props = { manaMax = 200, mana = 200, manaChargeSpeed = 55 },
    },
    revolver = {
        name = "Hiisi revolver",
        action = "EW_GUN_REVOLVER",
        grip_x = 2,
        tip_x = 10,
        props = { manaMax = 170, mana = 170, manaChargeSpeed = 45 },
    },
}

-- Variants for other biomes have the same file names in other folders.
local GUNS_BY_ENEMY = {
    scavenger_smg = { "rifle", "smg" },
    shotgunner = { "shotgun", "pistol" },
    shotgunner_weak = { "shotgun", "pistol" },
    shotgunner_hell = { "shotgun", "pistol" },
    sniper = { "sniper", "revolver" },
    sniper_hell = { "sniper", "revolver" },
    scavenger_leader = { "revolver", "smg" },
}

-- Same names as in scripts/make_gun_art.py. The first one is how the enemies' guns look like.
local SKINS = {
    { name = "standard" },
    { name = "camo", file = "camo" },
    { name = "winter", file = "winter" },
    { name = "metallic", file = "metallic" },
    { name = "painted", file = "painted" },
    { name = "engraved", file = "engraved" },
    { name = "desert", file = "desert" },
    { name = "jungle", file = "jungle" },
    { name = "digital camo", file = "digital" },
    { name = "carbon fiber", file = "carbon" },
    { name = "gold", file = "gold" },
    { name = "rusted", file = "rusted" },
    { name = "tiger", file = "tiger" },
    { name = "lava", file = "lava" },
    { name = "galaxy", file = "galaxy" },
    { name = "neon", file = "neon" },
    { name = "frozen", file = "frozen" },
    { name = "dragon scales", file = "dragon" },
}

-- One for the element, one for the shot, the others are for attachments.
local MIN_SLOTS = 3
local MAX_SLOTS = 8

local pending = {}

local is_bullet = {}
for _, shot in ipairs(parts.SHOTS) do
    is_bullet[dir .. shot.projectile .. ".xml"] = true
end

function module.is_bullet(file)
    return is_bullet[file] == true
end

-- Returns guns that this enemy can drop, if there are any.
function module.get_guns_of(file)
    local folder, enemy = string.match(file or "", "^data/entities/animals/(.-)([^/]+)%.xml$")
    if enemy == nil or folder == "illusions/" then
        return
    end
    return GUNS_BY_ENEMY[enemy]
end

-- Called by entity_sync_helper, while the entity is still there.
-- Everyone sees the enemy die, but only its owner makes the drop. It's synced to others like any other item.
function module.enemy_died(entity, x, y, file)
    if ctx.proxy_opt.classes then
        return
    end
    local guns = module.get_guns_of(file)
    if guns == nil or not util.is_my_enemy(entity) then
        return
    end
    SetRandomSeed(x + GameGetFrameNum(), y + entity)
    if Random(1, 100) <= (ctx.proxy_opt.gun_drop_chance or 30) then
        -- Nothing can be bought for these guns, so they have to be good enough without it.
        table.insert(pending, { guns[Random(1, #guns)], x, y, 1 + stages.get(x, y) })
    end
end

-- All elements and regular shots are equally likely, `element` is nil for regular ones.
function module.roll_custom()
    local elements = parts.ELEMENTS.get_for("guns")
    return {
        element = elements[Random(0, #elements)],
        skin = SKINS[Random(1, #SKINS)],
        slots = Random(MIN_SLOTS, MAX_SLOTS),
    }
end

function module.get_all_guns()
    local guns = {}
    for gun, _ in pairs(GUNS) do
        table.insert(guns, gun)
    end
    -- Everyone needs them in the same order.
    table.sort(guns)
    return guns
end

-- `custom` is nil for guns like the enemies have them.
local function get_name(gun, custom, level)
    local name = GUNS[gun].name
    if custom ~= nil and custom.element ~= nil then
        name = custom.element.gun_name .. " " .. name
    end
    name = name .. " Lv." .. item_level.clamp(level)
    if custom ~= nil and custom.skin.file ~= nil then
        name = name .. " (" .. custom.skin.name .. ")"
    end
    return name
end

-- See card_menu.lua for what is in it.
function module.get_card(gun, custom, level)
    local info = GUNS[gun]
    local shot = parts.get_shot(info.action)
    local damage = shot.damage * item_level.get_multiplier(level) * 25
    local image = dir .. gun .. ".png"
    if custom.skin.file ~= nil then
        image = dir .. "skins/" .. gun .. "_" .. custom.skin.file .. ".png"
    end
    local bullets = shot.count > 1 and " x" .. shot.count or ""
    local lines = {
        string.format("Damage: %.1f", damage) .. bullets,
        string.format("Speed: %.1f per second", parts.get_rate(shot)),
        "Magazine: " .. shot.magazine.rounds,
    }
    for _, line in ipairs(shot.lines) do
        table.insert(lines, line)
    end
    table.insert(lines, "Slots: " .. custom.slots)
    table.insert(lines, custom.element and custom.element.description or "Regular shots")
    return { title = get_name(gun, custom, level), image = image, lines = lines }
end

function module.spawn_gun(gun, x, y, custom, level)
    local info = GUNS[gun]
    local delay = parts.get_shot(info.action).delay
    local wand = EZWand(EntityLoad(dir .. "gun.xml", x, y - 4))
    wand:SetProperties(info.props)
    wand:SetProperties({ castDelay = delay, rechargeTime = delay })
    local sprite = dir .. gun .. "_sprite.xml"
    if custom ~= nil then
        local element, skin = custom.element, custom.skin
        if skin.file ~= nil then
            sprite = dir .. "skins/" .. gun .. "_" .. skin.file .. ".xml"
        end
        fitting.assemble(wand.entity_id, custom.slots, info.action, element and element.id)
    else
        wand:AddSpells(info.action)
        wand:SetFrozen(false, true)
    end
    wand:SetSprite(sprite, info.grip_x or 4, 3, info.tip_x, -0.5)
    wand:SetName(get_name(gun, custom, level), true)
    item_level.set(wand.entity_id, level)
    return wand.entity_id
end

function module.on_projectile_fired(shooter, projectile)
    if shooter == ctx.my_player.entity then
        magazines.on_shot(projectile)
    end
end

-- Everyone's game does this for every shot, so that they agree on the damage.
function module.on_projectile_fired_post(shooter, projectile)
    if not module.is_bullet(EntityGetFilename(projectile)) then
        return
    end
    local component = EntityGetFirstComponentIncludingDisabled(projectile, "ProjectileComponent")
    local level = item_level.get(player_fns.get_active_held_item(shooter))
    if component ~= nil then
        stats.multiply_damage(component, item_level.get_multiplier(level))
    end
end

function module.on_world_update()
    local guns = pending
    pending = {}
    for _, drop in ipairs(guns) do
        module.spawn_gun(drop[1], drop[2], drop[3], nil, drop[4])
    end
    magazines.update()
    weapon_lock.update()
    if gunsmith ~= nil then
        gunsmith.update()
    end
end

return module
