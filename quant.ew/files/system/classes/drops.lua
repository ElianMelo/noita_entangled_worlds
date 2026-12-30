-- Enemies leave drop bags. There is only one of each for the whole team, and what is in it is decided when somebody
-- opens it: something for the class of that player. Strong enemies do it more often, bosses always.
--
-- Same as with dropped gold, everyone has their own copy of every bag. Whoever opens one asks the host for it, and the
-- host gives it to the first one who asks. What comes out of it is synced like any other item, so players can throw it
-- to somebody else.

local stages = dofile_once("mods/quant.ew/files/core/stages.lua")
local gun_drops = dofile_once("mods/quant.ew/files/system/gun_drops/gun_drops.lua")
local wands = dofile_once("mods/quant.ew/files/system/roguelite/wands.lua")
local EZWand = dofile_once("mods/quant.ew/files/lib/EZWand.lua")

local dir = "mods/quant.ew/files/system/classes/"
local items = dofile_once(dir .. "items.lua")

local rpc = net.new_rpc_namespace()

local drops = {}

-- In percent.
local DEFAULT_CHANCE = 12
local DEFAULT_GUN_CHANCE = 30
-- Health that players see. Flies and other small ones don't have anything, strong ones drop more often.
local MIN_HEALTH = 8
local STRONG_HEALTH = 100
local STRONG_MULTIPLIER = 2

local BAG = dir .. "bag.xml"
local THROW_UP = -60
-- Bags only exist as entities when they are closer to the camera than this.
local LOAD_RADIUS = 600
local ASK_AGAIN_FRAMES = 60
-- The host saves them with the world.
local SAVED = "ew_drop_bags"
local SAVE_INTERVAL = 120

-- id -> { x, y, stage }, `stage` is how many levels were done where it was dropped.
local bags = {}
-- Bags that somebody has already got. Messages of different players can come in any order.
local taken = {}
-- Stages of bags that the host gave to this player, but that weren't opened yet.
local won = {}

local id_prefix
local last_id = 0
local new_game_plus
local last_saved

---- Who drops them

local function is_boss(entity)
    return EntityHasTag(entity, "boss") or EntityHasTag(entity, "miniboss")
end

local function get_chance(entity, file)
    local chance = ctx.proxy_opt.class_drop_chance or DEFAULT_CHANCE
    -- They dropped their guns before there were bags.
    local gun_chance = 0
    if ctx.proxy_opt.gun_drops and gun_drops.get_guns_of(file) ~= nil then
        gun_chance = ctx.proxy_opt.gun_drop_chance or DEFAULT_GUN_CHANCE
    end
    if chance > 0 and is_boss(entity) then
        return 100
    end
    local _, max_hp = util.get_ent_health(entity)
    local health = max_hp * 25 / math.max(0.01, ctx.proxy_opt.enemy_hp_scale or 1)
    if health < MIN_HEALTH then
        chance = 0
    elseif health >= STRONG_HEALTH then
        chance = chance * STRONG_MULTIPLIER
    end
    return math.max(chance, gun_chance)
end

local function make_id()
    if id_prefix == nil then
        -- Players can come back to the same run, their new bags have to be different from the old ones.
        local year, month, day, hour, minute, second = GameGetDateAndTimeUTC()
        id_prefix = string.format("%s-%d%02d%02d%02d%02d%02d-", ctx.my_id, year, month, day, hour, minute, second)
    end
    last_id = last_id + 1
    return id_prefix .. last_id
end

-- Everyone sees the enemy die, but this is only called by the game of its owner.
function drops.enemy_died(entity, x, y, file)
    if string.find(file or "", "/illusions/", 1, true) or EntityHasTag(entity, "polymorphed_player") then
        return
    end
    SetRandomSeed(x * 3 + GameGetFrameNum(), y - entity)
    if Random(1, 100) <= get_chance(entity, file) then
        rpc.bag_dropped(make_id(), math.floor(x), math.floor(y) - 4, stages.get(x, y), THROW_UP)
    end
end

---- Bags in the world

local function kill_entity(bag)
    if bag.entity ~= nil and EntityGetIsAlive(bag.entity) then
        EntityKill(bag.entity)
    end
    bag.entity = nil
end

local function spawn_entity(bag, speed)
    bag.entity = util.load_ephemerial(BAG, bag.x, bag.y)
    local velocity = EntityGetFirstComponentIncludingDisabled(bag.entity, "VelocityComponent")
    if velocity ~= nil then
        ComponentSetValue2(velocity, "mVelocity", 0, speed or 0)
    end
end

-- They would fall through the part of the world that isn't there yet.
local function can_exist_at(x, y)
    local camera_x, camera_y = GameGetCameraPos()
    return math.abs(x - camera_x) < LOAD_RADIUS
        and math.abs(y - camera_y) < LOAD_RADIUS
        and DoesWorldExistAt(math.floor(x) - 8, math.floor(y) - 16, math.floor(x) + 8, math.floor(y) + 8)
end

local function add_bag(id, x, y, stage)
    if bags[id] ~= nil or taken[id] then
        return
    end
    bags[id] = { x = x, y = y, stage = stage, asked_at = -ASK_AGAIN_FRAMES }
    return bags[id]
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.bag_dropped(id, x, y, stage, speed)
    local bag = add_bag(id, x, y, stage)
    if bag ~= nil and can_exist_at(x, y) then
        spawn_entity(bag, speed)
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.bag_given(id, peer_id, stage)
    if taken[id] then
        return
    end
    taken[id] = true
    local bag = bags[id]
    bags[id] = nil
    if bag ~= nil and bag.entity ~= nil and EntityGetIsAlive(bag.entity) then
        shoot_projectile(bag.entity, "data/entities/particles/gold_pickup.xml", bag.x, bag.y, 0, 0)
        kill_entity(bag)
    end
    if peer_id == ctx.my_id then
        table.insert(won, stage)
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.ask_for_bag(id)
    if ctx.is_host and bags[id] ~= nil then
        rpc.bag_given(id, ctx.rpc_peer_id, bags[id].stage)
    end
end

-- Called in every game that sees somebody press the button.
util.add_cross_call("ew_open_drop_bag", function(player, entity)
    if player ~= ctx.my_player.entity or not player_fns.is_my_player_in_control() then
        return
    end
    if (ctx.my_player.class or "") == "" then
        GamePrint("Choose a class first, it decides what is in the bag")
        return
    end
    for id, bag in pairs(bags) do
        if bag.entity == entity then
            if GameGetFrameNum() - bag.asked_at >= ASK_AGAIN_FRAMES then
                bag.asked_at = GameGetFrameNum()
                rpc.ask_for_bag(id)
            end
            return
        end
    end
end)

-- Somebody has joined.
function drops.send_all()
    if not ctx.is_host then
        return
    end
    for id, bag in pairs(bags) do
        rpc.bag_dropped(id, math.floor(bag.x), math.floor(bag.y), bag.stage)
    end
end

local function save()
    local lines = {}
    for id, bag in pairs(bags) do
        table.insert(lines, string.format("%s,%d,%d,%d", id, math.floor(bag.x), math.floor(bag.y), bag.stage))
    end
    table.sort(lines)
    local text = table.concat(lines, ";")
    if text ~= last_saved then
        last_saved = text
        GlobalsSetValue(SAVED, text)
    end
end

-- The others get them from the host.
function drops.load()
    if not ctx.is_host then
        return
    end
    for id, x, y, stage in string.gmatch(GlobalsGetValue(SAVED, ""), "([^,;]+),(-?%d+),(-?%d+),(%d+)") do
        add_bag(id, tonumber(x), tonumber(y), tonumber(stage))
    end
end

local function update_bag(bag)
    if bag.entity ~= nil and EntityGetIsAlive(bag.entity) then
        local x, y = EntityGetTransform(bag.entity)
        if can_exist_at(x, y) then
            bag.x, bag.y = x, y
        else
            -- It comes back at the last place that was fine.
            kill_entity(bag)
        end
    elseif can_exist_at(bag.x, bag.y) then
        spawn_entity(bag)
    end
end

---- Opening them

local function get_name(wand)
    local name = EZWand(wand):GetName()
    return name ~= nil and name ~= "" and name or "a wand"
end

local function open(player, class, stage)
    local x, y = EntityGetTransform(player)
    local item = items.create_drop(class, stage, x, y)
    if item == nil then
        return
    end
    -- Spells of mages stay on the ground. EZWand.IsWand can't be asked about them, they have no AbilityComponent.
    if EntityGetFirstComponentIncludingDisabled(item, "AbilityComponent") == nil then
        GamePrint("In the bag: a spell")
    elseif #wands.get_all(player) < wands.MAX then
        wands.give(player, item)
        GamePrint("In the bag: " .. get_name(item))
    else
        GamePrint("You can't carry more, this is on the ground now: " .. get_name(item))
    end
end

-- `player` is nil if they can't do anything now.
function drops.update(player, class)
    local count = SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")
    if new_game_plus ~= nil and new_game_plus ~= count then
        -- It's another world now.
        for _, bag in pairs(bags) do
            kill_entity(bag)
        end
        bags = {}
    end
    new_game_plus = count

    for _, bag in pairs(bags) do
        update_bag(bag)
    end
    if player ~= nil and class ~= "" and won[1] ~= nil then
        open(player, class, table.remove(won, 1))
    end
    if ctx.is_host and GameGetFrameNum() % SAVE_INTERVAL == 0 then
        save()
    end
end

return drops
