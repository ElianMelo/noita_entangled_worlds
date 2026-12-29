-- How far players have got: 0 in the first level, 1 more for every holy mountain that they left behind.

local tether = dofile_once("mods/quant.ew/files/system/player_tether/player_tether.lua")

local stages = {}

local places
if ctx.proxy_opt.boss_arenas then
    places = dofile_once("mods/quant.ew/files/system/boss_arenas/places.lua")
end

function stages.get(x, y)
    if places ~= nil then
        -- Arenas are high above the world, but they belong to a level.
        local arena = places.get_arena_at(x, y)
        if arena ~= nil then
            return arena - 1
        end
    end
    return math.floor(tether.get_depth(x, y))
end

function stages.of_entity(entity)
    local x, y = EntityGetTransform(entity)
    if x == nil then
        return 0
    end
    return stages.get(x, y)
end

return stages
