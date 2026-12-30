-- Where the arenas are: carved into the solid bricks right of every holy mountain. They are smaller than one chunk of
-- the world and don't cross the edge of one, so the whole room is loaded as soon as a player is in it.
-- Also used by scripts of the bosses, so there can't be anything from the rest of the mod in here.
-- scripts/make_arena_art.py draws the rooms, sizes have to be the same there.

local places = {}

places.WIDTH = 480
places.HEIGHT = 336
places.WALL = 20
-- There are this many rooms and bosses.
places.MAX = 7

local LEFT = 1040
-- The room is this much below the top of its row.
local TOP = 112

-- Top edges of the rows of the world where holy mountains are, there is one arena for each of them. There are fewer
-- in new game plus, so boss_arenas.lua changes it there.
local ROWS = "ew_arena_rows"
local NORMAL_ROWS = "1024,2560,4608,6144,8192,10240,12800"

local rows, rows_text

local function get_rows()
    local text = GlobalsGetValue(ROWS, NORMAL_ROWS)
    if text ~= rows_text then
        rows_text = text
        rows = {}
        for row in string.gmatch(text, "%-?%d+") do
            if #rows < places.MAX then
                table.insert(rows, tonumber(row))
            end
        end
    end
    return rows
end

function places.set_rows(new_rows)
    GlobalsSetValue(ROWS, table.concat(new_rows, ","))
end

function places.get_amount()
    return #get_rows()
end

-- Position of the top left corner.
function places.get_corner(arena)
    return LEFT, get_rows()[arena] + TOP
end

function places.get_center(arena)
    local x, y = places.get_corner(arena)
    return x + places.WIDTH / 2, y + places.HEIGHT / 2
end

function places.get_floor(arena)
    local _, y = places.get_corner(arena)
    return y + places.HEIGHT - places.WALL
end

-- Players start at the left side, `i` is 1 for the first one.
function places.get_start(arena, i)
    local x = places.get_corner(arena)
    return x + places.WALL + 18 + (i - 1) % 10 * 10, places.get_floor(arena) - 8
end

-- There are no platforms at this place in any of the rooms.
function places.get_boss_start(arena)
    local x = places.get_corner(arena)
    return x + 265, places.get_floor(arena) - 26
end

-- The way back is where nobody stands at the start.
function places.get_exit(arena)
    local x = places.get_center(arena)
    return x, places.get_floor(arena) - 14
end

-- Returns the number of the arena at this position, or nil. `margin` makes it bigger, or smaller if it's negative.
function places.get_arena_at(x, y, margin)
    margin = margin or 0
    if x < LEFT - margin or x > LEFT + places.WIDTH + margin then
        return
    end
    for arena = 1, places.get_amount() do
        local _, top = places.get_corner(arena)
        if y >= top - margin and y <= top + places.HEIGHT + margin then
            return arena
        end
    end
end

return places
