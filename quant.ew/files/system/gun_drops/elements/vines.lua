-- Slows down whoever this is on. Positions are synced by the owner of the enemy.
local util = dofile_once("mods/quant.ew/files/resource/util_min.lua")

local SLOWER = 0.72

local enemy = EntityGetRootEntity(GetUpdatedEntityID())
if util.do_i_own(enemy) then
    local character_data = EntityGetFirstComponent(enemy, "CharacterDataComponent")
    if character_data ~= nil then
        local vx, vy = ComponentGetValue2(character_data, "mVelocity")
        -- It would fall slowly too.
        ComponentSetValue2(character_data, "mVelocity", vx * SLOWER, vy < 0 and vy * SLOWER or vy)
    end
end
