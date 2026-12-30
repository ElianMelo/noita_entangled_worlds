-- Keeps the shelves of shops where they belong. The game of only one player fills a shop, and only that one had its
-- shelves. If the game of somebody else decided what the world looks like there, the shelves were gone for everyone
-- and the spells fell on the floor.
--
-- Now everyone is told where the shelves are, and every game puts them up by itself. They are repaired as long as
-- something is for sale on them, and what is for sale doesn't fall anymore.

local rpc = net.new_rpc_namespace()

local module = {}

local MATERIALS = "data/biome_impl/temple/shop_second_row.png"
local COLORS = "data/biome_impl/temple/shop_second_row_visual.png"
-- Size of the board itself, the picture is higher.
local WIDTH, BOARD_HEIGHT = 16, 6
-- What is for sale stands this much above the top of its shelf.
local ITEM_HEIGHT = 4

local SAVED = "ew_shop_shelves"
local CHECK_INTERVAL = 10
local CHECK_DISTANCE = 600
-- Shelves are also repaired without anything on them for this many frames after they were seen for the first time. The
-- things for sale can arrive later than the shelves.
local NEW_FRAMES = 900

-- "x,y" -> position of the upper left corner, and `first_seen` frame
local shelves
-- Shops are different in new game plus.
local saved_name

local function get_shelves()
    local name = SAVED .. SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")
    if saved_name ~= name then
        saved_name = name
        shelves = {}
        for x, y in string.gmatch(GlobalsGetValue(name, ""), "(-?[%d%.]+),(-?[%d%.]+);") do
            shelves[x .. "," .. y] = { x = tonumber(x), y = tonumber(y) }
        end
    end
    return shelves
end

local function add_shelf(x, y)
    local key = string.format("%.2f,%.2f", x, y)
    if get_shelves()[key] == nil then
        shelves[key] = { x = tonumber(string.format("%.2f", x)), y = tonumber(string.format("%.2f", y)) }
        GlobalsSetValue(saved_name, GlobalsGetValue(saved_name, "") .. key .. ";")
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.add_shelves(positions)
    for _, position in ipairs(positions) do
        add_shelf(position[1], position[2])
    end
end

function module.on_should_send_updates()
    local positions = {}
    for _, shelf in pairs(get_shelves()) do
        table.insert(positions, { shelf.x, shelf.y })
    end
    if #positions > 0 then
        rpc.add_shelves(positions)
    end
end

-- Returns the entities that are for sale on it.
local function get_items(shelf)
    local items = {}
    local x, y = shelf.x + WIDTH / 2, shelf.y - ITEM_HEIGHT
    for _, card in ipairs(EntityGetInRadiusWithTag(x, y, 14, "card_action") or {}) do
        local card_x, card_y = EntityGetTransform(card)
        local is_there = math.abs(card_x - x) <= WIDTH / 2 and card_y <= shelf.y + 1
        local is_for_sale = EntityGetFirstComponentIncludingDisabled(card, "ItemCostComponent") ~= nil
        if is_there and is_for_sale and EntityGetRootEntity(card) == card then
            table.insert(items, card)
        end
    end
    return items
end

-- The game turns it on again when somebody drops the item.
local function hold(card, shelf)
    local physics = EntityGetFirstComponent(card, "SimplePhysicsComponent")
    if physics == nil then
        return
    end
    EntitySetComponentIsEnabled(card, physics, false)
    local velocity = EntityGetFirstComponentIncludingDisabled(card, "VelocityComponent")
    if velocity ~= nil then
        ComponentSetValue2(velocity, "mVelocity", 0, 0)
    end
    local x = EntityGetTransform(card)
    EntitySetTransform(card, x, shelf.y - ITEM_HEIGHT)
end

local new_shelves = {}

-- Called while a shop is filled by this game, after the item of the shelf was created. See wang_hooks.lua.
util.add_cross_call("ew_shop_shelf", function(x, y)
    for _, card in ipairs(get_items({ x = x, y = y })) do
        hold(card, { x = x, y = y })
    end
    table.insert(new_shelves, { x, y })
end)

local function is_complete(shelf)
    for _, x in ipairs({ 2.5, WIDTH / 2, WIDTH - 2.5 }) do
        if not RaytracePlatforms(shelf.x + x, shelf.y - 1, shelf.x + x, shelf.y + BOARD_HEIGHT - 2) then
            return false
        end
    end
    return true
end

local function update_shelf(shelf)
    if not DoesWorldExistAt(shelf.x - 4, shelf.y - 20, shelf.x + WIDTH + 4, shelf.y + WIDTH + 4) then
        return
    end
    shelf.first_seen = shelf.first_seen or GameGetFrameNum()
    local items = get_items(shelf)
    for _, card in ipairs(items) do
        if util.do_i_own(card) then
            hold(card, shelf)
        end
    end
    local is_new = GameGetFrameNum() - shelf.first_seen < NEW_FRAMES
    if (is_new or #items > 0) and not is_complete(shelf) then
        LoadPixelScene(MATERIALS, COLORS, shelf.x, shelf.y, "", true)
    end
end

function module.on_world_update()
    if #new_shelves > 0 then
        rpc.add_shelves(new_shelves)
        new_shelves = {}
    end
    if GameGetFrameNum() % CHECK_INTERVAL ~= 7 then
        return
    end
    local x, y = GameGetCameraPos()
    for _, shelf in pairs(get_shelves()) do
        if math.abs(shelf.x - x) < CHECK_DISTANCE and math.abs(shelf.y - y) < CHECK_DISTANCE then
            update_shelf(shelf)
        end
    end
end

return module
