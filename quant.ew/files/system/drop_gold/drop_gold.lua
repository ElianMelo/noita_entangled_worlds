-- Press a key to drop 10 gold for teammates, hold it to keep dropping.
-- Everyone has their own copy of every coin. Whoever touches one asks the host for it, and the host gives it to
-- the first one who asks, so the same coin can't be picked up twice.

local rpc = net.new_rpc_namespace()

local module = {}

local AMOUNT = 10
local DEFAULT_KEY = 11 -- H

-- Holding the key drops one coin at first, and starts dropping more after a while.
local REPEAT_DELAY_FRAMES = 30
local REPEAT_FRAMES = 6

local THROW_SPEED = 130
local PICKUP_RADIUS = 14
-- Coins only exist as entities when they are closer to the camera than this.
local LOAD_RADIUS = 600
local ASK_AGAIN_FRAMES = 60
-- Enough for a coin that was thrown up to fall down again.
local BLOCKED_FRAMES = 60
local TEXT_FRAMES = 60

local coin_file = "mods/quant.ew/files/system/drop_gold/coin.xml"

local gui = GuiCreate()

local coins = {}
-- Coins that somebody has already got. Messages of different players can come in any order.
local taken = {}

local id_prefix
local last_id = 0

local held_frames = 0
local was_hint_shown = false

local text
local text_until = 0
local dropped_in_a_row = 0

-- Gold that the host gave us, but that we couldn't put into the wallet yet.
local owed = 0

local function get_wallet()
    return EntityGetFirstComponentIncludingDisabled(ctx.my_player.entity, "WalletComponent")
end

local function show_text(new_text)
    text = new_text
    text_until = GameGetFrameNum() + TEXT_FRAMES
end

local function make_id()
    if id_prefix == nil then
        -- Players can come back to the same run, their new coins have to be different from the old ones.
        local year, month, day, hour, minute, second = GameGetDateAndTimeUTC()
        id_prefix = string.format("%s-%d%02d%02d%02d%02d%02d-", ctx.my_id, year, month, day, hour, minute, second)
    end
    last_id = last_id + 1
    return id_prefix .. last_id
end

local function kill_entity(coin)
    if coin.entity ~= nil and EntityGetIsAlive(coin.entity) then
        EntityKill(coin.entity)
    end
    coin.entity = nil
end

local function spawn_entity(coin, vx, vy)
    coin.entity = util.load_ephemerial(coin_file, coin.x, coin.y)
    local velocity = EntityGetFirstComponentIncludingDisabled(coin.entity, "VelocityComponent")
    if velocity ~= nil then
        ComponentSetValue2(velocity, "mVelocity", vx or 0, vy or 0)
    end
end

-- Coins would fall through the part of the world that isn't there yet.
local function can_exist_at(x, y)
    local camera_x, camera_y = GameGetCameraPos()
    return math.abs(x - camera_x) < LOAD_RADIUS
        and math.abs(y - camera_y) < LOAD_RADIUS
        and DoesWorldExistAt(math.floor(x) - 8, math.floor(y) - 8, math.floor(x) + 8, math.floor(y) + 8)
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.coin_dropped(id, x, y, vx, vy, dropped_by)
    if coins[id] ~= nil or taken[id] then
        return
    end
    local coin = { x = x, y = y, asked_at = -ASK_AGAIN_FRAMES }
    if dropped_by == ctx.my_id then
        -- We have to walk away from our own coin first, otherwise it would be picked up right away.
        coin.is_blocked = true
        coin.blocked_until = GameGetFrameNum() + BLOCKED_FRAMES
    end
    coins[id] = coin
    if can_exist_at(x, y) then
        spawn_entity(coin, vx, vy)
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.coin_given(id, peer_id)
    taken[id] = true
    local coin = coins[id]
    coins[id] = nil
    if coin ~= nil and coin.entity ~= nil and EntityGetIsAlive(coin.entity) then
        shoot_projectile(coin.entity, "data/entities/particles/gold_pickup.xml", coin.x, coin.y, 0, 0)
        kill_entity(coin)
    end
    if peer_id == ctx.my_id then
        owed = owed + AMOUNT
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.ask_for_coin(id)
    if ctx.is_host and coins[id] ~= nil then
        rpc.coin_given(id, ctx.rpc_peer_id)
    end
end

-- Somebody has joined.
function module.on_should_send_updates()
    if not ctx.is_host then
        return
    end
    for id, coin in pairs(coins) do
        rpc.coin_dropped(id, coin.x, coin.y, 0, 0)
    end
end

local function drop()
    local player = ctx.my_player.entity
    local wallet = get_wallet()
    local money = wallet and ComponentGetValue2(wallet, "money") or 0
    if money < AMOUNT then
        show_text("You don't have " .. AMOUNT .. " gold to drop")
        return
    end
    ComponentSetValue2(wallet, "money", money - AMOUNT)

    local x, y = EntityGetTransform(player)
    local aim_x, aim_y = 0, 0
    local controls = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    if controls ~= nil then
        aim_x, aim_y = ComponentGetValue2(controls, "mAimingVectorNormalized")
    end
    rpc.coin_dropped(make_id(), x, y - 5, aim_x * THROW_SPEED, aim_y * THROW_SPEED - 40, ctx.my_id)

    dropped_in_a_row = dropped_in_a_row + AMOUNT
    show_text("Dropped " .. dropped_in_a_row .. " gold")
end

local function update_key()
    local key = tonumber(ModSettingGet("quant.ew.rebind_drop_gold") or DEFAULT_KEY) or DEFAULT_KEY
    if not was_hint_shown then
        was_hint_shown = true
        local key_name = key == DEFAULT_KEY and "H" or "your drop gold button"
        GamePrint("Press " .. key_name .. " to drop " .. AMOUNT .. " gold for teammates")
    end
    if ctx.is_texting or not InputIsKeyDown(key) or not player_fns.is_my_player_in_control() then
        held_frames = 0
        dropped_in_a_row = 0
        return
    end
    if held_frames == 0 or (held_frames >= REPEAT_DELAY_FRAMES and held_frames % REPEAT_FRAMES == 0) then
        drop()
    end
    held_frames = held_frames + 1
end

local function update_coin(coin)
    if coin.entity ~= nil and EntityGetIsAlive(coin.entity) then
        local x, y = EntityGetTransform(coin.entity)
        if can_exist_at(x, y) then
            coin.x, coin.y = x, y
        else
            -- It comes back at the last place that was fine.
            kill_entity(coin)
        end
    elseif can_exist_at(coin.x, coin.y) then
        spawn_entity(coin)
    end
end

local function update_coins()
    local frame = GameGetFrameNum()
    local can_pick_up = player_fns.is_my_player_in_control()
    local player_x, player_y = EntityGetTransform(ctx.my_player.entity)
    for id, coin in pairs(coins) do
        update_coin(coin)
        if coin.entity ~= nil and can_pick_up then
            local dx, dy = coin.x - player_x, coin.y - player_y
            local is_touched = dx * dx + dy * dy < PICKUP_RADIUS * PICKUP_RADIUS
            if coin.is_blocked then
                coin.is_blocked = is_touched or frame < coin.blocked_until
            elseif is_touched and frame - coin.asked_at >= ASK_AGAIN_FRAMES then
                coin.asked_at = frame
                -- When we are the host, this removes the coin right away. That's fine while going through a table.
                rpc.ask_for_coin(id)
            end
        end
    end
end

local function receive_owed()
    -- The wallet of a polymorphed player gets overwritten.
    if owed == 0 or ctx.my_player.currently_polymorphed then
        return
    end
    local wallet = get_wallet()
    if wallet ~= nil then
        ComponentSetValue2(wallet, "money", ComponentGetValue2(wallet, "money") + owed)
        show_text("Picked up " .. owed .. " gold")
        owed = 0
    end
end

function module.on_world_update()
    update_key()
    update_coins()
    receive_owed()

    GuiStartFrame(gui)
    GuiZSet(gui, 11)
    if text ~= nil and GameGetFrameNum() < text_until then
        local w, h = GuiGetScreenDimensions(gui)
        local text_w = GuiGetTextDimensions(gui, text)
        GuiText(gui, (w - text_w) / 2, h * 0.65, text)
    end
end

return module
