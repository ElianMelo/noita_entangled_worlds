local get_who_shot = dofile_once("mods/quant.ew/files/system/gun_drops/elements/who_shot.lua")

local RADIUS = 24
local DAMAGE = 0.2

local burst = GetUpdatedEntityID()
local x, y = EntityGetTransform(burst)
local shooter = get_who_shot(burst)
for _, enemy in ipairs(EntityGetInRadiusWithTag(x, y, RADIUS, "enemy") or {}) do
    if EntityGetFirstComponent(enemy, "DamageModelComponent") ~= nil then
        EntityInflictDamage(enemy, DAMAGE, "DAMAGE_EXPLOSION", "explosion", "NORMAL", 0, 0, shooter, x, y, 1)
    end
end
EntityLoad("data/entities/particles/particle_explosion/main_small.xml", x, y)
GamePlaySound("data/audio/Desktop/explosion.bank", "explosions/magic_rocket_big", x, y)
