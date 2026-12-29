-- What makes warriors different besides their weapons:
--   fury: every hit makes the next ones stronger, until they stop hitting for a few seconds
--   dash: a quick jump to where they aim, nothing hurts them during it
--   killing something with one of their weapons heals them

local melee = dofile_once("mods/quant.ew/files/system/classes/melee.lua")
local stages = dofile_once("mods/quant.ew/files/core/stages.lua")

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")

local warrior = {}

local DEFAULT_KEY = 20 -- Q
-- Weapons that hit several times in a row don't fill it at once.
local FURY_INTERVAL = 10

local gui = GuiCreate()

-- player -> `stacks`, `last` and `finish` in frames. Everyone's game counts it for all warriors, as they all see the
-- hits.
local fury = {}

local dash
local dash_ready_frame = 0
local was_hint_shown = false

local function is_warrior(player)
    local player_data = player_fns.get_player_data_by_local_entity_id(player)
    return player_data ~= nil and player_data.class == "warrior"
end

function warrior.get_fury(player)
    local current = fury[player]
    if current == nil or GameGetFrameNum() > current.finish then
        return 0
    end
    return current.stacks
end

function melee.on_hit(player)
    local frame = GameGetFrameNum()
    if not is_warrior(player) then
        return
    end
    local stacks = warrior.get_fury(player)
    local current = fury[player] or { last = -FURY_INTERVAL }
    if frame - current.last >= FURY_INTERVAL then
        stacks = math.min(info.FURY_MAX, stacks + 1)
        current.last = frame
    end
    current.stacks = stacks
    current.finish = frame + info.FURY_FRAMES
    fury[player] = current
end

-- Others can use the weapons too, but they aren't as good with them.
function melee.get_multiplier(player)
    if not is_warrior(player) then
        return 1
    end
    local growth = 1 + info.MELEE_GROWTH * stages.of_entity(player)
    return growth * (1 + warrior.get_fury(player) * info.FURY_DAMAGE / 100)
end

-- Called when the local player has killed an enemy.
function warrior.on_kill()
    local player = ctx.my_player.entity
    if not player_fns.is_my_player_in_control() or not is_warrior(player) then
        return
    end
    local wand = player_fns.get_active_held_item(player)
    if wand == nil or wand == 0 or not EntityGetIsAlive(wand) or melee.inspect(wand) == nil then
        return
    end
    local hp, max_hp, has_hp = util.get_ent_health(player)
    if has_hp and hp > 0 and hp < max_hp then
        -- With shared health, the damage system notices the change and tells the host.
        util.set_ent_health(player, { math.min(max_hp, hp + max_hp * info.KILL_HEAL / 100) })
        local x, y = EntityGetTransform(player)
        EntityLoad(dir .. "heal_spark.xml", x, y - 4)
    end
end

---- Dash

local function get_key()
    return tonumber(ModSettingGet("quant.ew.rebind_dash") or DEFAULT_KEY) or DEFAULT_KEY
end

local function get_key_name()
    return get_key() == DEFAULT_KEY and "Q" or "your dash button"
end

local function start_dash(player)
    local controls = EntityGetFirstComponentIncludingDisabled(player, "ControlsComponent")
    local x, y = ComponentGetValue2(controls, "mAimingVectorNormalized")
    if x == 0 and y == 0 then
        return
    end
    local frame = GameGetFrameNum()
    dash = { x = x, y = y, finish = frame + info.DASH_FRAMES }
    dash_ready_frame = frame + info.DASH_COOLDOWN
    LoadGameEffectEntityTo(player, dir .. "dash_protection.xml")
    local player_x, player_y = EntityGetTransform(player)
    GamePlaySound("data/audio/Desktop/projectiles.bank", "player_projectiles/bullet_disc/create", player_x, player_y)
end

local function update_dash(player)
    local character_data = EntityGetFirstComponentIncludingDisabled(player, "CharacterDataComponent")
    if character_data == nil then
        dash = nil
        return
    end
    local x, y = EntityGetTransform(player)
    EntityLoad(dir .. "dash_spark.xml", x, y - 4)
    if GameGetFrameNum() >= dash.finish then
        -- Doesn't slide on forever.
        local speed = info.DASH_SPEED * 0.3
        ComponentSetValue2(character_data, "mVelocity", dash.x * speed, dash.y * speed)
        dash = nil
        return
    end
    ComponentSetValue2(character_data, "mVelocity", dash.x * info.DASH_SPEED, dash.y * info.DASH_SPEED)
end

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw(player)
    local lines = {}
    local stacks = warrior.get_fury(player)
    if stacks > 0 then
        table.insert(lines, { "Fury +" .. stacks * info.FURY_DAMAGE .. "%", 1, 0.55, 0.3 })
    end
    local wait = dash_ready_frame - GameGetFrameNum()
    if wait > 0 then
        table.insert(lines, { string.format("Dash %.1f", wait / 60), 0.75, 0.85, 1 })
    end
    local x, y = EntityGetTransform(player)
    local gui_x, gui_y = world2gui(x, y + 7)
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    for i, line in ipairs(lines) do
        GuiZSetForNextWidget(gui, 11)
        GuiColorSetForNextWidget(gui, line[2], line[3], line[4], 0.9)
        GuiText(gui, gui_x - GuiGetTextDimensions(gui, line[1]) / 2, gui_y + (i - 1) * 9, line[1])
    end
end

-- `player` is nil if the local player can't do anything now, or isn't a warrior.
function warrior.update(player)
    -- Also removes what was shown before.
    GuiStartFrame(gui)
    if player == nil then
        dash = nil
        return
    end
    if not was_hint_shown then
        was_hint_shown = true
        GamePrint("Press " .. get_key_name() .. " to dash to where you aim, nothing hurts you during it")
    end
    local can_dash = not ctx.is_texting and not ctx.is_inventory_open and GameGetFrameNum() >= dash_ready_frame
    if can_dash and InputIsKeyJustDown(get_key()) then
        start_dash(player)
    end
    if dash ~= nil then
        update_dash(player)
    end
    if not ctx.is_inventory_open then
        draw(player)
    end
end

return warrior
