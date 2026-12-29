-- Where the arenas are: in the empty sky far left of the mountain, too far from each other to see the next one.
-- Also used by scripts of the bosses, so there can't be anything from the rest of the mod in here.
-- scripts/make_arena_art.py draws the rooms, sizes have to be the same there.

local places = {}

places.AMOUNT = 7
places.WIDTH = 640
places.HEIGHT = 320
places.WALL = 40

local LEFT, TOP = -9600, -3400
local STEP_X, STEP_Y = 1700, 800
local COLUMNS = 4

-- Position of the top left corner.
function places.get_corner(arena)
    local column, row = (arena - 1) % COLUMNS, math.floor((arena - 1) / COLUMNS)
    return LEFT + column * STEP_X, TOP + row * STEP_Y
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
    return x + places.WALL + 24 + (i - 1) % 10 * 12, places.get_floor(arena) - 8
end

-- The way back is where nobody stands at the start.
function places.get_exit(arena)
    local x = places.get_center(arena)
    return x, places.get_floor(arena) - 14
end

-- Returns the number of the arena at this position, or nil. `margin` makes it bigger, or smaller if it's negative.
function places.get_arena_at(x, y, margin)
    margin = margin or 0
    for arena = 1, places.AMOUNT do
        local left, top = places.get_corner(arena)
        if
            x >= left - margin
            and x <= left + places.WIDTH + margin
            and y >= top - margin
            and y <= top + places.HEIGHT + margin
        then
            return arena
        end
    end
end

return places
