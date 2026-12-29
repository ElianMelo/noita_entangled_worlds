-- Adds two liquids that can be found in random potions:
-- - jumpscare: whoever touches or drinks it gets a scary face and a loud noise.
-- - heal: heals whoever touches or drinks it.
-- They have to be the same for everyone, because the world is synced with ids of materials.

local dir = "mods/quant.ew/files/system/custom_potions/"

ModMaterialsFileAdd(dir .. "materials.xml")
ModLuaFileAppend("data/scripts/status_effects/status_list.lua", dir .. "append/status_list.lua")

-- Scripts of items can't see settings of the lobby.
local potion_script = dir .. "append/potion.lua"
local chance = tonumber(ctx.proxy_opt.custom_potion_chance) or 40
ModTextFileSetContent(
    potion_script,
    (ModTextFileGetContent(potion_script):gsub("local CHANCE = %d+", "local CHANCE = " .. math.floor(chance)))
)
ModLuaFileAppend("data/scripts/items/potion.lua", potion_script)

local module = {}

-- Part of max health per second.
local HEAL_SPEED = 0.1

local SCARE_FRAMES = 80
local FADE_FRAMES = 20
-- Has to be without the liquid for this long to be scared again. Otherwise it would go on until it dries.
local SCARE_AGAIN_FRAMES = 60 * 10
local SCARE_IMAGE = dir .. "jumpscare.png"
local SCARE_IMAGE_W, SCARE_IMAGE_H = 320, 180
-- Sounds that aren't in the game would need a sound bank made with FMOD, so it's a few loud ones at once.
local SCARE_SOUNDS = {
    { "data/audio/Desktop/event_cues.bank", "event_cues/orb_distant_monster/create" },
    { "data/audio/Desktop/event_cues.bank", "event_cues/angered_the_gods/create" },
    { "data/audio/Desktop/projectiles.bank", "player_projectiles/megalaser/launch" },
}

local gui = GuiCreate()

-- Effects that were on the local player since the last update.
local active = {}

local last_scary_frame = -math.huge
local scare_start

-- Other players have effects here too, but their own game takes care of those.
util.add_cross_call("ew_custom_potion", function(effect, entity)
    if ctx.my_player ~= nil and entity == ctx.my_player.entity then
        active[effect] = true
    end
end)

local function heal()
    local player = ctx.my_player.entity
    if not EntityGetIsAlive(player) or EntityHasTag(player, "ew_notplayer") then
        return
    end
    local hp, max_hp, has_hp = util.get_ent_health(player)
    if has_hp and hp > 0 and hp < max_hp then
        -- With shared health, the damage system notices the change and tells the host.
        util.set_ent_health(player, { math.min(max_hp, hp + max_hp * HEAL_SPEED / 60) })
    end
end

local function start_scare()
    scare_start = GameGetFrameNum()
    local x, y = GameGetCameraPos()
    for _, sound in ipairs(SCARE_SOUNDS) do
        GamePlaySound(sound[1], sound[2], x, y)
    end
end

local function draw_scare()
    local age = GameGetFrameNum() - scare_start
    if age >= SCARE_FRAMES then
        scare_start = nil
        return
    end
    -- Jumps at the player in a few frames, then keeps shaking.
    local size = 1.04 + 0.12 * math.min(1, age / 6)
    local alpha = math.min(1, (SCARE_FRAMES - age) / FADE_FRAMES)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = math.max(w / SCARE_IMAGE_W, h / SCARE_IMAGE_H) * size
    local shake_x, shake_y = math.sin(age * 2.3) * w * 0.012, math.cos(age * 3.1) * h * 0.012
    GuiZSet(gui, -10000)
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    GuiImage(
        gui,
        1,
        (w - SCARE_IMAGE_W * scale) / 2 + shake_x,
        (h - SCARE_IMAGE_H * scale) / 2 + shake_y,
        SCARE_IMAGE,
        alpha,
        scale
    )
end

function module.on_world_update()
    if active.EW_HEAL then
        heal()
    end
    if active.EW_JUMPSCARE then
        local frame = GameGetFrameNum()
        if frame - last_scary_frame > SCARE_AGAIN_FRAMES then
            start_scare()
        end
        last_scary_frame = frame
    end
    active = {}

    GuiStartFrame(gui)
    if scare_start ~= nil then
        draw_scare()
    end
end

return module
