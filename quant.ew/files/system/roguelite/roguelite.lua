-- The upgrade tree. It's saved and shown by the proxy of the host, here players earn coins for it,
-- and upgrades that have been bought are applied to the run.
--
-- Values of upgrades are in ctx.proxy_opt.roguelite_<id>, those that weren't bought are missing.
-- See NODES in noita_proxy/src/roguelite.rs for the list.

local dir = "mods/quant.ew/files/system/roguelite/"

local tether = dofile_once("mods/quant.ew/files/system/player_tether/player_tether.lua")
local wands = dofile_once(dir .. "wands.lua")
local wand_offer = dofile_once(dir .. "wand_offer.lua")

local module = {}

local CHECK_INTERVAL = 30
-- Players get items a bit later, when the game has given them everything they usually start with.
local GIFTS_DELAY = 30

-- These stay with the world, so nobody gets anything twice in one run.
local STARTED = "ew_roguelite_started"
local PENDING_GIFTS = "ew_roguelite_gifts"

local BOUGHT_MARKER = "ew_roguelite_bought"

local BOSS_TAGS = { "boss", "miniboss", "boss_dragon" }
local BOSS_FILES = { "/boss_fish/fish_giga", "/boss_gate/gate_monster_" }

local DAMAGE_TYPES = {
    "melee",
    "projectile",
    "explosion",
    "electricity",
    "fire",
    "drill",
    "slice",
    "ice",
    "physics_hit",
    "radioactive",
    "poison",
}

local SPELL_LEVEL = 2

-- Useful for everyone, and without anything that could ruin the run.
local STARTING_PERKS = {
    "BREATH_UNDERWATER",
    "CRITICAL_HIT",
    "FASTER_LEVITATION",
    "HOVER_BOOST",
    "IRON_STOMACH",
    "ITEM_RADAR",
    "LOW_HP_DAMAGE_BOOST",
    "LOW_RECOIL",
    "MOVEMENT_FASTER",
    "PROTECTION_ELECTRICITY",
    "PROTECTION_EXPLOSION",
    "PROTECTION_FIRE",
    "PROTECTION_MELEE",
    "PROTECTION_RADIOACTIVITY",
    "REPELLING_CAPE",
    "SAVING_GRACE",
    "SHIELD",
    "STAINLESS_ARMOUR",
    "STRONG_KICK",
    "WAND_RADAR",
}

local gui = GuiCreate()

local GAIN_FRAMES = 75
-- Coins that come one after another are shown as one number.
local GAIN_MERGE_FRAMES = 20

local coins = ctx.proxy_opt.roguelite_coins or 0
local gain
local spawn_frame = 0
local reached_levels = {}
-- Parts of a gold piece that weren't given yet.
local gold_left = 0

ModLuaFileAppend("data/scripts/perks/perk_pickup.lua", dir .. "append/perk_pickup.lua")
ModLuaFileAppend("data/scripts/items/shop_effect.lua", dir .. "append/shop_effect.lua")
if ctx.proxy_opt.roguelite_cast_speed ~= nil then
    ModLuaFileAppend("data/scripts/gun/gun.lua", dir .. "append/gun.lua")
end
if ctx.proxy_opt.roguelite_gold_bonus ~= nil then
    ModLuaFileAppend("data/scripts/items/gold_pickup.lua", dir .. "append/gold_pickup.lua")
end

local function value(id)
    return ctx.proxy_opt["roguelite_" .. id] or 0
end

local function is_alive_and_well(player)
    return EntityGetIsAlive(player)
        and not ctx.my_player.currently_polymorphed
        and not EntityHasTag(player, "ew_notplayer")
        and not EntityHasTag(player, "polymorphed")
end

local function earn(what)
    net.proxy_send("roguelite", what)
end

---- Coins

local function is_boss(entity, file)
    for _, tag in ipairs(BOSS_TAGS) do
        if EntityHasTag(entity, tag) then
            return true
        end
    end
    for _, part in ipairs(BOSS_FILES) do
        if string.find(file, part, 1, true) then
            return true
        end
    end
    return false
end

-- Called by entity_sync_helper, while the entity is still there.
function module.enemy_died(entity, file, responsible)
    file = file or ""
    if
        not util.is_my_enemy(entity)
        or EntityHasTag(entity, "polymorphed_player")
        or string.find(file, "/illusions/", 1, true)
    then
        return
    end
    local boss = is_boss(entity, file)
    if not boss and not EntityHasTag(entity, "enemy") then
        return
    end
    -- Enemies fight each other too.
    if
        responsible ~= nil
        and responsible ~= 0
        and responsible ~= entity
        and EntityGetIsAlive(responsible)
        and EntityHasTag(responsible, "enemy")
    then
        return
    end
    local _, max_hp = util.get_ent_health(entity)
    local scale = math.max(0.01, ctx.proxy_opt.enemy_hp_scale or 1)
    local hp = math.max(0, math.min(1000000, max_hp * 25 / scale))
    earn(string.format("kill %d %d", math.floor(hp + 0.5), boss and 1 or 0))
end

util.add_cross_call("ew_roguelite_perk", function(who)
    if who == ctx.my_player.entity then
        earn("perk")
    end
end)

util.add_cross_call("ew_roguelite_purchase", function(who, item)
    if who ~= ctx.my_player.entity then
        return
    end
    -- The item keeps its script, so it's called again if it was dropped.
    if EntityGetIsAlive(item) then
        if wands.has_marker(item, BOUGHT_MARKER) then
            return
        end
        wands.add_marker(item, BOUGHT_MARKER)
    end
    earn("purchase")
end)

local function check_wands(player, can_earn)
    local is_changed = false
    for _, wand in ipairs(wands.get_all(player)) do
        if wands.improve(wand) then
            is_changed = true
            if can_earn then
                earn("wand")
            end
        end
    end
    if is_changed then
        CrossCall("ew_api_force_send_inventory")
    end
end

local function check_level(player)
    local x, y = EntityGetTransform(player)
    local holy_mountain = tether.get_holy_mountain(x, y)
    if holy_mountain == nil then
        return
    end
    local level = SessionNumbersGetValue("NEW_GAME_PLUS_COUNT") .. "_" .. holy_mountain
    if not reached_levels[level] then
        reached_levels[level] = true
        -- Everyone tells about it, but the host counts every level only once.
        earn("level " .. level)
    end
end

---- Upgrades

local function add_gold(amount)
    local wallet = EntityGetFirstComponentIncludingDisabled(ctx.my_player.entity, "WalletComponent")
    if wallet ~= nil then
        ComponentSetValue2(wallet, "money", ComponentGetValue2(wallet, "money") + amount)
    end
end

util.add_cross_call("ew_roguelite_gold", function(who, amount)
    if who ~= ctx.my_player.entity or amount <= 0 then
        return
    end
    gold_left = gold_left + amount * value("gold_bonus") / 100
    local whole = math.floor(gold_left)
    if whole > 0 then
        gold_left = gold_left - whole
        add_gold(whole)
    end
end)

local function add_max_health(player, amount)
    if ctx.proxy_opt.game_mode == "shared_health" then
        -- Everyone has the same health, the host keeps it.
        if ctx.is_host then
            local health = ctx.cap.health
            health.set_max_health(health.max_health() + amount)
            health.set_health(health.health() + amount)
        end
        return
    end
    local hp, max_hp, has_hp = util.get_ent_health(player)
    if has_hp then
        util.set_ent_health(player, { hp + amount, max_hp + amount })
    end
end

local function reduce_damage(player, percent)
    local damage_model = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if damage_model == nil then
        return
    end
    for _, damage_type in ipairs(DAMAGE_TYPES) do
        local multiplier = ComponentObjectGetValue2(damage_model, "damage_multipliers", damage_type)
        if multiplier ~= nil then
            ComponentObjectSetValue2(
                damage_model,
                "damage_multipliers",
                damage_type,
                multiplier * (1 - percent / 100)
            )
        end
    end
end

local function increase_meta(player, component_name, fields, percent)
    local component = EntityGetFirstComponentIncludingDisabled(player, component_name)
    if component == nil or percent == 0 then
        return
    end
    for _, field in ipairs(fields) do
        local old = tonumber(ComponentGetMetaCustom(component, field))
        if old ~= nil then
            ComponentSetMetaCustom(component, field, old * (1 + percent / 100))
        end
    end
end

local function apply_to_new_player(player)
    if value("max_health") > 0 then
        add_max_health(player, value("max_health") / 25)
    end
    if value("resist") > 0 then
        reduce_damage(player, value("resist"))
    end
    if value("start_gold") > 0 then
        add_gold(value("start_gold"))
    end
    increase_meta(player, "CharacterDataComponent", { "fly_time_max" }, value("levitation"))
    increase_meta(
        player,
        "CharacterPlatformingComponent",
        { "run_velocity", "velocity_min_x", "velocity_max_x", "fly_velocity_x" },
        value("move_speed")
    )
    if value("extra_perk") > 0 then
        local count = tonumber(GlobalsGetValue("TEMPLE_PERK_COUNT", "3")) or 3
        GlobalsSetValue("TEMPLE_PERK_COUNT", tostring(count + value("extra_perk")))
    end
    if value("perk_reroll") > 0 then
        -- The price is 200 * 2 ^ count.
        local count = tonumber(GlobalsGetValue("TEMPLE_PERK_REROLL_COUNT", "0")) or 0
        GlobalsSetValue("TEMPLE_PERK_REROLL_COUNT", tostring(count - value("perk_reroll")))
    end
end

-- Different for every player, unless they should start with the same things.
local function get_seed()
    if ctx.proxy_opt.same_loadout then
        return 0, 0
    end
    -- Same parts of the id as in ew_per_peer_seed, but small enough to be a position in the world.
    local x = tonumber(string.sub(ctx.my_id, 8, 12), 16) or 0
    local y = tonumber(string.sub(ctx.my_id, 12), 16) or 0
    return x % 1999, y % 1997
end

local function give_perks(player, amount, seed_x, seed_y)
    dofile_once("data/scripts/perks/perk.lua")
    local banned = "," .. string.gsub(ctx.proxy_opt.perk_ban_list or "", "%s", "") .. ","
    local available = {}
    for _, perk in ipairs(STARTING_PERKS) do
        if
            not string.find(banned, "," .. perk .. ",", 1, true)
            and get_perk_with_id(perk_list, perk) ~= nil
            and not GameHasFlagRun(get_perk_picked_flag_name(perk))
        then
            table.insert(available, perk)
        end
    end
    SetRandomSeed(seed_x + 53, seed_y + 11)
    for _ = 1, math.min(amount, #available) do
        local perk = table.remove(available, Random(1, #available))
        perk_pickup(nil, player, perk, true, false, true)
    end
end

local function give_gifts(player)
    local x, y = EntityGetTransform(player)
    local seed_x, seed_y = get_seed()
    for i = 1, value("start_potion") do
        -- What is inside depends on the place where it was created.
        local potion = EntityLoad("data/entities/items/pickup/potion.xml", seed_x + i * 71, seed_y - i * 37)
        EntitySetTransform(potion, x, y)
        GamePickUpInventoryItem(player, potion, false)
    end
    for i = 1, value("start_spells") do
        local spell = GetRandomAction(seed_x + i * 41, seed_y + i * 29, SPELL_LEVEL, i)
        if spell ~= nil and spell ~= "" then
            GamePickUpInventoryItem(player, CreateItemActionEntity(spell, x, y), false)
        end
    end
    if value("start_perk") > 0 then
        give_perks(player, value("start_perk"), seed_x, seed_y)
    end
    CrossCall("ew_api_force_send_inventory")
end

-- Everyone's game does it for shots of all players, so they agree on the damage.
function module.on_projectile_fired_post(shooter, projectile)
    if shooter == nil or not EntityHasTag(shooter, "ew_peer") then
        return
    end
    local component = EntityGetFirstComponentIncludingDisabled(projectile, "ProjectileComponent")
    if component == nil then
        return
    end
    local damage = 1 + value("damage") / 100
    if damage > 1 then
        -- Negative damage is healing.
        local own = ComponentGetValue2(component, "damage")
        if own > 0 then
            ComponentSetValue2(component, "damage", own * damage)
        end
        for _, damage_type in ipairs(DAMAGE_TYPES) do
            local typed = ComponentObjectGetValue2(component, "damage_by_type", damage_type)
            if typed ~= nil and typed > 0 then
                ComponentObjectSetValue2(component, "damage_by_type", damage_type, typed * damage)
            end
        end
        local explosion = ComponentObjectGetValue2(component, "config_explosion", "damage")
        if explosion ~= nil and explosion > 0 then
            ComponentObjectSetValue2(component, "config_explosion", "damage", explosion * damage)
        end
    end
    if value("crit") > 0 then
        local chance = ComponentObjectGetValue2(component, "damage_critical", "chance")
        if chance ~= nil then
            ComponentObjectSetValue2(component, "damage_critical", "chance", chance + value("crit"))
        end
    end
end

---- Screen

function module.on_roguelite_coins(total, gained)
    coins = total or coins
    if gained == nil or gained <= 0 then
        return
    end
    local frame = GameGetFrameNum()
    if gain ~= nil and frame - gain.frame < GAIN_MERGE_FRAMES then
        gained = gained + gain.amount
    end
    gain = { amount = gained, frame = frame }
end

local function draw_coins()
    GuiStartFrame(gui)
    GuiZSet(gui, 11)
    local _, h = GuiGetScreenDimensions(gui)
    local x, y = 4, h - 24
    GuiImage(gui, 1, x, y, dir .. "coin.png", 1, 1, 1)
    local text = tostring(coins)
    GuiText(gui, x + 12, y - 1, text)
    if gain ~= nil then
        local age = (GameGetFrameNum() - gain.frame) / GAIN_FRAMES
        if age >= 1 then
            gain = nil
            return
        end
        local text_w = GuiGetTextDimensions(gui, text)
        GuiColorSetForNextWidget(gui, 1, 0.84, 0.32, math.min(1, 2 - age * 2))
        GuiText(gui, x + 18 + text_w, y - 1 - age * 8, "+" .. gain.amount)
    end
end

---- Hooks

function module.on_local_player_spawn(my_player)
    spawn_frame = GameGetFrameNum()
    GlobalsSetValue("ew_roguelite_cast_speed", tostring(value("cast_speed")))
    if not ctx.is_new_run or GameHasFlagRun("ew_flag_notplayer_active") then
        return
    end
    apply_to_new_player(my_player.entity)
    GlobalsSetValue(PENDING_GIFTS, "1")
    if value("wand_offer") > 0 then
        wand_offer.start()
    end
end

function module.on_world_update()
    draw_coins()

    local player = ctx.my_player.entity
    local can_act = is_alive_and_well(player)
    if can_act and GameGetFrameNum() % CHECK_INTERVAL == 11 then
        -- Wands that players start with don't give coins.
        local is_first_check = GlobalsGetValue(STARTED, "") == ""
        check_wands(player, not is_first_check)
        if is_first_check then
            GlobalsSetValue(STARTED, "1")
        end
        check_level(player)
    end
    if
        can_act
        and GameGetFrameNum() - spawn_frame > GIFTS_DELAY
        and GlobalsGetValue(PENDING_GIFTS, "") == "1"
    then
        GlobalsSetValue(PENDING_GIFTS, "")
        give_gifts(player)
    end
    local is_watching_others = ctx.spectating_over_peer_id ~= nil and ctx.spectating_over_peer_id ~= ctx.my_id
    wand_offer.update(can_act and not is_watching_others and player or nil)
end

return module
