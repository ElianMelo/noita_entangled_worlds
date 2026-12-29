-- Everyone picks a class at the start of the run, and after that is only offered things that are made for it.
-- The upgrade tree isn't needed for this, but its upgrades of the wand offer also count for these offers.

local dir = "mods/quant.ew/files/system/classes/"

ModLuaFileAppend("data/scripts/gun/gun_actions.lua", dir .. "actions.lua")
-- Has to be after the one of randomize_perks.
ModLuaFileAppend("data/scripts/perks/perk.lua", dir .. "perks.lua")

local card_menu = dofile_once("mods/quant.ew/files/core/card_menu.lua")
local offer_queue = dofile_once("mods/quant.ew/files/core/offer_queue.lua")
local stages = dofile_once("mods/quant.ew/files/core/stages.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local magazines = dofile_once("mods/quant.ew/files/system/gun_drops/magazines.lua")
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")
local info = dofile_once(dir .. "info.lua")
local items = dofile_once(dir .. "items.lua")
local melee = dofile_once(dir .. "melee.lua")
local summons = dofile_once(dir .. "summons.lua")
local warrior = dofile_once(dir .. "warrior.lua")

local rpc = net.new_rpc_namespace()

local module = {}

-- Saved with the world of the player. Also read by perks.lua.
local CLASS = "ew_class"
local MAGE_WAND = "ew_mage_wand"
local CHECK_INTERVAL = 30

local queue = offer_queue.new("ew_class_offer")
local menu = card_menu.new()

local class_cards = {}
for _, class in ipairs(info.CLASSES) do
    table.insert(class_cards, { title = class.name, image = class.image, lines = class.lines, button = "[Choose]" })
end

local is_bullet = {}
for _, shot in ipairs(parts.SHOTS) do
    is_bullet["mods/quant.ew/files/system/gun_drops/" .. shot.projectile .. ".xml"] = true
end

-- What can be picked in the current offer, and the number of this offer.
local offered
local offered_number

function module.get_class()
    return GlobalsGetValue(CLASS, "")
end

---- Others have to know the class, as shots are simulated by everyone

rpc.opts_reliable()
function rpc.set_class(id)
    ctx.rpc_player_data.class = id
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.choose_class(id)
    ctx.rpc_player_data.class = id
    local class = info.get_class(id)
    if class ~= nil then
        GamePrint((ctx.rpc_player_data.name or "A teammate") .. " is a " .. class.name)
    end
end

rpc.opts_reliable()
function rpc.add_shared_health(amount)
    if ctx.is_host then
        stats.add_shared_health(amount)
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.warrior_kill(peer_id)
    if peer_id == ctx.my_id then
        warrior.on_kill()
    end
end

function module.on_should_send_updates()
    if module.get_class() ~= "" then
        rpc.set_class(module.get_class())
    end
end

function module.on_local_player_spawn(my_player)
    my_player.class = module.get_class()
end

---- Choosing

local function become_warrior(player)
    if ctx.proxy_opt.game_mode == "shared_health" then
        local amount = info.WARRIOR_HEALTH / 25
        if ctx.is_host then
            stats.add_shared_health(amount)
        else
            rpc.add_shared_health(amount)
        end
    else
        local _, max_hp = util.get_ent_health(player)
        stats.add_max_health(player, max_hp * info.WARRIOR_HEALTH / 100)
    end
    stats.reduce_damage(player, info.WARRIOR_RESISTANCE)
end

local function choose(player, class)
    GlobalsSetValue(CLASS, class.id)
    rpc.choose_class(class.id)
    if class.id == "warrior" then
        become_warrior(player)
    end
    module.add_offer(0)
end

-- `stage` is how many levels are done already, things get better with it.
function module.add_offer(stage)
    queue:add(stage)
end

local function take(player, item)
    if not wands.has_space(player) then
        return false
    end
    local x, y = EntityGetTransform(player)
    wands.give(player, item.create(x, y))
    for i, spell in ipairs(item.spells or {}) do
        CreateItemActionEntity(spell, x + i * 8 - 12, y - 8)
    end
    return true
end

-- `player` is nil if they can't choose anything now.
local function update_menu(player)
    menu:start_frame()
    if player == nil or ctx.is_inventory_open or ctx.is_texting then
        return
    end
    local class = module.get_class()
    if class == "" then
        local picked = menu:draw("Choose your class", class_cards, false)
        if picked ~= nil then
            choose(player, info.CLASSES[picked])
        end
        return
    end

    local number, stage = queue:get()
    if number == nil then
        return
    end
    if offered_number ~= number then
        offered_number = number
        offered = { items = items.roll(class, number, stage), cards = {} }
        for i, item in ipairs(offered.items) do
            offered.cards[i] = item.card
        end
    end
    local picked = menu:draw("Choose your equipment", offered.cards, true)
    if picked == "skip" or (picked ~= nil and take(player, offered.items[picked])) then
        queue:remove()
    end
end

---- What classes are good at

local function improve_wands(player)
    for _, wand in ipairs(wands.get_all(player)) do
        if not wands.has_marker(wand, MAGE_WAND) then
            wands.add_marker(wand, MAGE_WAND)
            local ability = EntityGetFirstComponentIncludingDisabled(wand, "AbilityComponent")
            for _, field in ipairs({ "mana_max", "mana", "mana_charge_speed" }) do
                local value = ComponentGetValue2(ability, field)
                ComponentSetValue2(ability, field, math.floor(value * (1 + info.MAGE_MANA / 100) + 0.5))
            end
        end
    end
end

local function get_growth(shooter, file)
    if summons.is_summon(shooter) then
        return info.SUMMON_GROWTH
    end
    local player_data = player_fns.get_player_data_by_local_entity_id(shooter)
    local class = player_data and player_data.class
    if class == "gunner" and is_bullet[file] then
        return info.GUN_GROWTH
    elseif class == "mage" and not is_bullet[file] then
        return info.SPELL_GROWTH
    end
end

function module.on_projectile_fired(shooter, projectile)
    if shooter == ctx.my_player.entity then
        summons.on_shot(EntityGetFilename(projectile))
    end
end

-- Everyone's game does this for every shot, so that they agree on the damage.
function module.on_projectile_fired_post(shooter, projectile)
    if melee.get_weapon(projectile) ~= nil then
        -- It has its own bonuses, see warrior.lua.
        melee.on_shot(shooter, projectile)
        return
    end
    local growth = get_growth(shooter, EntityGetFilename(projectile))
    local component = EntityGetFirstComponentIncludingDisabled(projectile, "ProjectileComponent")
    if growth ~= nil and component ~= nil then
        stats.multiply_damage(component, 1 + growth * stages.of_entity(shooter))
    end
end

-- Called by entity_sync_helper on every game that sees the enemy die, while the entity is still there. Only the game
-- that the enemy belongs to tells who has killed it.
function module.enemy_died(entity, responsible)
    if not util.is_my_enemy(entity) or not EntityHasTag(entity, "enemy") then
        return
    end
    local killer = responsible and player_fns.get_player_data_by_local_entity_id(responsible)
    if killer ~= nil and killer.class == "warrior" then
        rpc.warrior_kill(killer.peer_id)
    end
end

function module.on_world_update()
    summons.update()
    melee.update()
    local player = player_fns.is_my_player_in_control() and ctx.my_player.entity or nil
    local class = module.get_class()
    magazines.reload_speed = class == "gunner" and info.GUNNER_RELOAD_SPEED or 1
    if class == "mage" and player ~= nil and GameGetFrameNum() % CHECK_INTERVAL == 17 then
        improve_wands(player)
    end
    warrior.update(class == "warrior" and player or nil)
    update_menu(player)
end

return module
