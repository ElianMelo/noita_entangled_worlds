-- Attacks with melee weapons cost stamina, it comes back when the player stops for a moment. Whoever uses all of it
-- can't attack until they have caught their breath.
-- Every player's own game counts it. The others only have to know who is exhausted, as they see the button being held.

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")
local fitting = dofile_once("mods/quant.ew/files/system/gun_drops/fitting.lua")

local rpc = net.new_rpc_namespace()

local stamina = {}

local BAR_WIDTH = 26
local BAR_HEIGHT = 2
-- The bar disappears after it has been full for this many frames.
local BAR_FRAMES = 40

local gui = GuiCreate()

local current = info.STAMINA
local last_use = -1000
-- `amount` from 0 to 1, `color` and `frame`
local extra_bar
local last_change = -1000
-- peer id -> true
local exhausted = {}

local function get_max()
    return info.STAMINA + (info.MORE_STAMINA[ctx.my_player.class] or 0)
end

rpc.opts_reliable()
function rpc.set_exhausted(is_exhausted)
    exhausted[ctx.rpc_peer_id] = is_exhausted or nil
end

function stamina.is_exhausted(player)
    if player == ctx.my_player.entity then
        return exhausted[ctx.my_id] == true
    end
    local player_data = player_fns.get_player_data_by_local_entity_id(player)
    return player_data ~= nil and exhausted[player_data.peer_id] == true
end

local function set_exhausted(is_exhausted)
    if (exhausted[ctx.my_id] == true) ~= is_exhausted then
        exhausted[ctx.my_id] = is_exhausted or nil
        rpc.set_exhausted(is_exhausted)
    end
end

-- Nothing happens if it isn't the local player.
function stamina.use(player, amount)
    if player ~= ctx.my_player.entity or amount <= 0 then
        return
    end
    last_use = GameGetFrameNum()
    current = math.max(0, current - amount)
    if current == 0 and not stamina.is_exhausted(player) then
        set_exhausted(true)
        local x, y = EntityGetTransform(player)
        GamePlaySound("data/audio/Desktop/ui.bank", "ui/item_move_over_new_slot", x, y)
    end
end

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw_rectangle(id, x, y, w, h, z, color)
    GuiZSetForNextWidget(gui, z)
    GuiImage(gui, id, x, y, dir .. "bar/" .. color .. ".png", 0.9, w, h)
end

local function draw(player, max)
    local x, y = EntityGetTransform(player)
    local center, top = world2gui(x, y + 6)
    local left = center - BAR_WIDTH / 2
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)
    draw_rectangle(1, left - 1, top - 1, BAR_WIDTH + 2, BAR_HEIGHT + 2, 12, "background")
    local color = stamina.is_exhausted(player) and "exhausted" or "stamina"
    if current > 0 then
        draw_rectangle(2, left, top, BAR_WIDTH * current / max, BAR_HEIGHT, 11, color)
    end
end

local function draw_extra_bar(player)
    local x, y = EntityGetTransform(player)
    local center, top = world2gui(x, y + 10)
    local left = center - BAR_WIDTH / 2
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiOptionsAdd(gui, GUI_OPTION.NoPositionTween)
    draw_rectangle(3, left - 1, top - 1, BAR_WIDTH + 2, BAR_HEIGHT + 2, 12, "background")
    if extra_bar.amount > 0 then
        draw_rectangle(4, left, top, BAR_WIDTH * extra_bar.amount, BAR_HEIGHT, 11, extra_bar.color)
    end
end

-- Another bar below the one for stamina. Has to be called on every frame while it should be there.
function stamina.show_bar(amount, color)
    extra_bar = { amount = amount, color = color, frame = GameGetFrameNum() }
end

-- `player` is nil if the local player can't do anything now, `wand` if they don't hold a melee weapon.
function stamina.update(player, wand)
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    local frame = GameGetFrameNum()
    local max = get_max()
    if frame - last_use > info.STAMINA_WAIT and current ~= max then
        current = math.min(max, current + info.STAMINA_REGENERATION)
        last_change = frame
    end
    current = math.min(max, current)
    if exhausted[ctx.my_id] and current >= info.STAMINA_RECOVERED then
        set_exhausted(false)
    end
    if player == nil or wand == nil then
        return
    end
    if exhausted[ctx.my_id] then
        fitting.block_shots(wand, 3)
    end
    local is_shown = current < max or frame - last_change < BAR_FRAMES
    if is_shown and not ctx.is_inventory_open then
        draw(player, max)
    end
    if extra_bar ~= nil and frame - extra_bar.frame <= 1 and not ctx.is_inventory_open then
        draw_extra_bar(player)
    end
end

return stamina
