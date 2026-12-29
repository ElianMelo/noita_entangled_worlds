-- Optional boss fights. There is a gate next to every portal to a holy mountain, the fight starts once all living
-- players stand at it. Everyone is moved to an arena in the sky, and comes back through a portal after the fight.
--
-- Everyone's game knows the whole state of the arenas: a fight is started by the first of the living players, and the
-- boss is beaten as soon as anyone sees it die. Doing one of these things twice changes nothing.

local dir = "mods/quant.ew/files/system/boss_arenas/"

local places = dofile_once(dir .. "places.lua")
local bosses = dofile_once(dir .. "bosses.lua")
local stats = dofile_once("mods/quant.ew/files/core/player_stats.lua")
local tether = dofile_once("mods/quant.ew/files/system/player_tether/player_tether.lua")

local classes, wand_offer
if ctx.proxy_opt.classes then
    classes = dofile_once("mods/quant.ew/files/system/classes/classes.lua")
else
    wand_offer = dofile_once("mods/quant.ew/files/system/roguelite/wand_offer.lua")
end

local rpc = net.new_rpc_namespace()

local module = {}

local PORTAL_TAG = "ew_level_portal"
for _, file in ipairs({ "teleport_liquid_powered", "teleport_boss_arena" }) do
    util.add_tag_to("data/entities/buildings/" .. file .. ".xml", PORTAL_TAG)
end

-- Where the ledge next to a portal is. The size is the one of rooms/gate.png.
local GATE_LEFT, GATE_TOP = 120, -86
local GATE_WIDTH, GATE_GROUND = 48, 40
local GATE_RADIUS = 34

local CHECK_INTERVAL = 10
-- How long everyone has to stand at a gate, in frames.
local COUNTDOWN = 180
local EXIT_COUNTDOWN = 90
-- The boss waits for everyone to arrive.
local BOSS_DELAY = 90
-- It comes back if it's missing for this long, for example because the world there wasn't loaded.
local BOSS_MISSING = 420
-- How much more health it has for every player after the first one.
local HEALTH_PER_PLAYER = 0.65
-- Players can't fall out of the arena while it's loading. They are let go after this many frames in any case.
local MAX_LOADING = 900
local HINT_DISTANCE = 260

local gui = GuiCreate()

-- arena -> position in front of the gate, only for those that were seen by this game
local gates = {}
-- `arena` that is being fought in, `since` when, `missing` frames without a boss, `health` it had, from 0 to 1.
local fight
-- Counts frames: everyone is at the gate of `arena`.
local gathering = { frames = 0 }
local exit_frames = 0
local is_moving = false
local shown_hint = {}
local new_game_plus

-- Everything starts over in new game plus.
local function key(name, arena)
    return "ew_arena_" .. SessionNumbersGetValue("NEW_GAME_PLUS_COUNT") .. "_" .. name .. (arena or "")
end

local function is_done(arena)
    return GlobalsGetValue(key("done", arena), "") == "1"
end

local function set_done(arena)
    GlobalsSetValue(key("done", arena), "1")
end

-- Where players come back to.
local function save_way_back(arena, x, y)
    GlobalsSetValue(key("way_back", arena), math.floor(x) .. "," .. math.floor(y))
end

local function get_way_back(arena)
    local x, y = string.match(GlobalsGetValue(key("way_back", arena), ""), "^(-?%d+),(-?%d+)$")
    if x ~= nil then
        return tonumber(x), tonumber(y)
    end
    return ctx.initial_player_pos.x, ctx.initial_player_pos.y
end

local function set_fight(arena)
    if arena == nil then
        fight = nil
        GlobalsSetValue(key("fight"), "")
        return
    end
    fight = { arena = arena, since = GameGetFrameNum(), missing = 0, health = 1 }
    GlobalsSetValue(key("fight"), tostring(arena))
end

---- Players

local function is_living(player_data)
    return not player_data.dc
        and player_data.entity ~= nil
        and EntityGetIsAlive(player_data.entity)
        and not EntityHasTag(player_data.entity, "ew_notplayer")
        and (player_data.status == nil or player_data.status.is_alive)
end

-- Sorted, so that everyone agrees on who is the first one.
local function get_living_players()
    local ids = {}
    for peer_id, player_data in pairs(ctx.players) do
        if is_living(player_data) then
            table.insert(ids, peer_id)
        end
    end
    table.sort(ids)
    return ids
end

local function get_my_index(living)
    for i, peer_id in ipairs(living) do
        if peer_id == ctx.my_id then
            return i
        end
    end
end

local function stop_falling(entity)
    local character_data = EntityGetFirstComponentIncludingDisabled(entity, "CharacterDataComponent")
    if character_data ~= nil then
        ComponentSetValue2(character_data, "mVelocity", 0, 0)
    end
end

local function is_ground_below(x, y)
    return (RaytracePlatforms(x, y, x, y + 40))
end

local function load_room(arena, is_again)
    local x, y = places.get_corner(arena)
    local room = dir .. "rooms/room_" .. arena
    LoadPixelScene(room .. ".png", "", x, y, room .. "_background.png", true, true, {}, 50, is_again)
end

-- Moves the local player far away, and keeps them there until the world around them is loaded.
-- `arena` is nil if it isn't one.
local function move_player(x, y, arena)
    if is_moving then
        return
    end
    is_moving = true
    async(function()
        local loaded_at
        for frame = 1, MAX_LOADING do
            local player = ctx.my_player.entity
            if not EntityGetIsAlive(player) then
                break
            end
            EntitySetTransform(player, x, y)
            stop_falling(player)
            local left, top, right, bottom = x - 40, y - 40, x + 40, y + 40
            if arena ~= nil then
                left, top = places.get_corner(arena)
                right, bottom = left + places.WIDTH, top + places.HEIGHT
            end
            if DoesWorldExistAt(math.floor(left), math.floor(top), math.floor(right), math.floor(bottom)) then
                if arena ~= nil and GlobalsGetValue(key("room", arena), "") == "" then
                    GlobalsSetValue(key("room", arena), "1")
                    load_room(arena, false)
                    loaded_at = frame
                elseif frame > 5 and is_ground_below(x, y) and (loaded_at == nil or frame > loaded_at + 5) then
                    break
                elseif arena ~= nil and (loaded_at == nil or frame > loaded_at + 120) then
                    -- It should be there, but the world was made again.
                    load_room(arena, true)
                    loaded_at = frame
                elseif arena == nil and frame > 60 then
                    break
                end
            end
            wait(1)
        end
        is_moving = false
    end)
end

---- Fights

local function enter(arena)
    local x, y = places.get_start(arena, get_my_index(get_living_players()) or 1)
    move_player(x, y, arena)
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.start_fight(arena, gate_x, gate_y)
    if fight ~= nil or is_done(arena) then
        return
    end
    save_way_back(arena, gate_x, gate_y)
    set_fight(arena)
    GamePrintImportant(bosses[arena].name, "Beat the boss to get out of the arena")
    if is_living(ctx.my_player) then
        enter(arena)
    end
end

local function get_boss(arena)
    for _, entity in ipairs(EntityGetWithTag("ew_arena_boss") or {}) do
        for _, var in ipairs(EntityGetComponentIncludingDisabled(entity, "VariableStorageComponent") or {}) do
            if ComponentGetValue2(var, "name") == "ew_arena_boss" and ComponentGetValue2(var, "value_int") == arena then
                return entity
            end
        end
    end
end

local function spawn_boss(arena, health_left, players)
    local boss = bosses[arena]
    local x, y = places.get_center(arena)
    local entity = EntityLoad(boss.path, x + places.WIDTH / 4, y + places.HEIGHT / 4)
    local new_game_plus = tonumber(SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")) or 0
    local health = boss.health
        / 25
        * (1 + HEALTH_PER_PLAYER * (players - 1))
        * (1 + new_game_plus)
        * math.max(1, ctx.proxy_opt.enemy_hp_scale or 1)
    util.set_ent_health(entity, { health * health_left, health })
    EntityLoad("data/entities/particles/teleportation_target.xml", x + places.WIDTH / 4, y + places.HEIGHT / 4)
end

-- Creatures that the boss has called go away with it.
local function remove_enemies(arena)
    local x, y = places.get_center(arena)
    for _, entity in ipairs(EntityGetInRadiusWithTag(x, y, places.WIDTH / 2, "enemy") or {}) do
        if util.do_i_own(entity) then
            local enemy_x, enemy_y = EntityGetTransform(entity)
            EntityLoad("data/entities/particles/teleportation_source.xml", enemy_x, enemy_y)
            EntityKill(entity)
        end
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.beat_boss(arena)
    if is_done(arena) then
        return
    end
    set_done(arena)
    set_fight(nil)
    local boss = bosses[arena]
    GamePrintImportant(boss.name .. " is defeated", "Everyone gets " .. boss.gold .. " gold and something new")
    async(function()
        -- Players can still be in the middle of dying together with the boss.
        wait(30)
        remove_enemies(arena)
        if ctx.cap.health.revive_at ~= nil and not is_living(ctx.my_player) then
            local x, y = places.get_exit(arena)
            if ctx.cap.health.revive_at(x, y) then
                wait(2)
                move_player(x, y, arena)
            end
        end
        stats.add_gold(boss.gold)
        if classes ~= nil then
            classes.add_offer(arena)
        else
            wand_offer.start(arena)
        end
    end)
end

-- Called by entity_sync_helper on every game that sees the enemy die, while the entity is still there.
function module.enemy_died(entity)
    if fight ~= nil and EntityHasTag(entity, "ew_arena_boss") then
        rpc.beat_boss(fight.arena)
    end
end

-- For players who join later.
rpc.opts_reliable()
function rpc.sync(done, ways_back, fight_arena)
    for arena = 1, places.AMOUNT do
        if done[arena] == 1 then
            set_done(arena)
        end
        if ways_back[arena] ~= "" then
            GlobalsSetValue(key("way_back", arena), ways_back[arena])
        end
    end
    if fight_arena ~= 0 and fight == nil and not is_done(fight_arena) then
        set_fight(fight_arena)
    end
end

function module.on_should_send_updates()
    if not ctx.is_host then
        return
    end
    local done, ways_back = {}, {}
    for arena = 1, places.AMOUNT do
        done[arena] = is_done(arena) and 1 or 0
        ways_back[arena] = GlobalsGetValue(key("way_back", arena), "")
    end
    rpc.sync(done, ways_back, fight and fight.arena or 0)
end

function module.on_local_player_spawn()
    -- The game was closed in the middle of a fight.
    local arena = tonumber(GlobalsGetValue(key("fight"), ""))
    if arena ~= nil and not is_done(arena) then
        set_fight(arena)
    end
end

local function update_fight(living)
    local arena = fight.arena
    local x, y = EntityGetTransform(ctx.my_player.entity)
    -- Somebody has dug a hole, or has just joined the game.
    if get_my_index(living) ~= nil and places.get_arena_at(x, y) ~= arena then
        enter(arena)
    end

    local boss = get_boss(arena)
    if boss ~= nil then
        local hp, max_hp = util.get_ent_health(boss)
        fight.was_seen = true
        fight.missing = 0
        fight.health = math.max(0.05, math.min(1, hp / math.max(0.01, max_hp)))
        return
    end
    fight.missing = fight.missing + CHECK_INTERVAL
    if get_my_index(living) == 1 and not is_moving then
        local delay = fight.was_seen and BOSS_MISSING or BOSS_DELAY
        if fight.missing >= delay and places.get_arena_at(x, y) == arena then
            fight.missing = 0
            fight.was_seen = true
            spawn_boss(arena, fight.health, #living)
        end
    end
end

---- Gates

-- Returns the arena that belongs to a portal, or nil if it doesn't lead to a holy mountain.
local function get_arena_of_portal(x, y)
    local depth = tether.get_depth(x, y)
    if depth ~= math.floor(depth) or depth + 1 > places.AMOUNT then
        return
    end
    -- The last one doesn't lead straight down.
    if tether.get_depth(x, y + 400) > depth or (y > 12300 and y < 12900) then
        return depth + 1
    end
end

local function find_gates()
    if new_game_plus ~= SessionNumbersGetValue("NEW_GAME_PLUS_COUNT") then
        -- It's another world now.
        new_game_plus = SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")
        gates = {}
        shown_hint = {}
    end
    for _, portal in ipairs(EntityGetWithTag(PORTAL_TAG) or {}) do
        local x, y = EntityGetTransform(portal)
        local arena = get_arena_of_portal(x, y)
        if arena ~= nil then
            local left, top = math.floor(x) + GATE_LEFT, math.floor(y) + GATE_TOP
            local gate_x, gate_y = left + GATE_WIDTH / 2, top + GATE_GROUND - 16
            local entities = EntityGetInRadiusWithTag(gate_x, gate_y, 20, "ew_arena_gate") or {}
            if is_done(arena) then
                gates[arena] = nil
                for _, entity in ipairs(entities) do
                    EntityKill(entity)
                end
            else
                gates[arena] = { x = gate_x, y = gate_y }
                -- They are saved with the world.
                if #entities == 0 and DoesWorldExistAt(left, top, left + GATE_WIDTH, top + GATE_GROUND) then
                    LoadPixelScene(dir .. "rooms/gate.png", "", left, top, "", true, true)
                    EntityLoad(dir .. "gate.xml", gate_x, gate_y)
                end
            end
        end
    end
end

local function count_players_at(gate, living)
    local count = 0
    for _, peer_id in ipairs(living) do
        local x, y = EntityGetTransform(ctx.players[peer_id].entity)
        if (x - gate.x) ^ 2 + (y - gate.y) ^ 2 <= GATE_RADIUS * GATE_RADIUS then
            count = count + 1
        end
    end
    return count
end

local function update_gates(living)
    local full
    for arena, gate in pairs(gates) do
        gate.players = count_players_at(gate, living)
        if #living > 0 and gate.players == #living then
            full = arena
        end
    end
    if full == nil or is_moving or gathering.arena ~= full then
        gathering = { arena = full, frames = 0 }
        return
    end
    gathering.frames = gathering.frames + CHECK_INTERVAL
    if gathering.frames >= COUNTDOWN and living[1] == ctx.my_id then
        gathering = { frames = 0 }
        rpc.start_fight(full, gates[full].x, gates[full].y)
    end
end

-- Everyone can leave whenever they want when there is no fight.
local function update_exit(living)
    local x, y = EntityGetTransform(ctx.my_player.entity)
    local arena = x and places.get_arena_at(x, y)
    if arena == nil or get_my_index(living) == nil or is_moving then
        exit_frames = 0
        return
    end
    local exit_x, exit_y = places.get_exit(arena)
    if #(EntityGetInRadiusWithTag(exit_x, exit_y, 20, "ew_arena_exit") or {}) == 0 then
        EntityLoad(dir .. "exit.xml", exit_x, exit_y)
    end
    if (x - exit_x) ^ 2 + (y - exit_y) ^ 2 > GATE_RADIUS * GATE_RADIUS then
        exit_frames = 0
        return
    end
    exit_frames = exit_frames + CHECK_INTERVAL
    if exit_frames >= EXIT_COUNTDOWN then
        exit_frames = 0
        local back_x, back_y = get_way_back(arena)
        move_player(back_x, back_y + 8)
    end
end

---- Texts

local function world2gui(x, y)
    local w, h = GuiGetScreenDimensions(gui)
    local scale = w
        / (MagicNumbersGetValue("VIRTUAL_RESOLUTION_X") + MagicNumbersGetValue("VIRTUAL_RESOLUTION_OFFSET_X"))
    local cam_x, cam_y = GameGetCameraPos()
    return w / 2 + scale * (x - cam_x), h / 2 + scale * (y - cam_y)
end

local function draw_label(x, y, lines)
    local gui_x, gui_y = world2gui(x, y)
    for i, line in ipairs(lines) do
        GuiZSetForNextWidget(gui, 11)
        GuiColorSetForNextWidget(gui, 1, i == 1 and 0.75 or 1, i == 1 and 0.6 or 1, 1)
        GuiText(gui, gui_x - GuiGetTextDimensions(gui, line) / 2, gui_y + (i - 1 - #lines) * 10, line)
    end
end

local function is_on_screen(x, y)
    local cam_x, cam_y = GameGetCameraPos()
    return math.abs(x - cam_x) < 230 and math.abs(y - cam_y) < 140
end

local function seconds_left(frames, countdown)
    return math.max(1, math.ceil((countdown - frames) / 60))
end

local function draw(living)
    GuiStartFrame(gui)
    if ctx.is_inventory_open or fight ~= nil then
        return
    end
    GuiOptionsAdd(gui, GUI_OPTION.NonInteractive)
    for arena, gate in pairs(gates) do
        if is_on_screen(gate.x, gate.y) then
            local status = string.format("%d of %d players are here", gate.players or 0, #living)
            if gathering.arena == arena then
                status = "The fight starts in " .. seconds_left(gathering.frames, COUNTDOWN)
            end
            draw_label(gate.x, gate.y - 20, { bosses[arena].name, status })
        end
    end
    local x, y = EntityGetTransform(ctx.my_player.entity)
    local arena = x and places.get_arena_at(x, y)
    if arena ~= nil then
        local exit_x, exit_y = places.get_exit(arena)
        local status = exit_frames > 0 and "Leaving in " .. seconds_left(exit_frames, EXIT_COUNTDOWN) or "Stand here"
        draw_label(exit_x, exit_y - 20, { "Way back", status })
    end
end

local function show_hint()
    local x, y = EntityGetTransform(ctx.my_player.entity)
    for arena, gate in pairs(gates) do
        if not shown_hint[arena] and x ~= nil and (gate.x - x) ^ 2 + (gate.y - y) ^ 2 < HINT_DISTANCE ^ 2 then
            shown_hint[arena] = true
            GamePrint("There is a boss arena at the red gate. It opens when everyone stands there")
        end
    end
end

function module.on_world_update()
    local living = get_living_players()
    if GameGetFrameNum() % CHECK_INTERVAL == 6 then
        find_gates()
        if fight ~= nil then
            gathering = { frames = 0 }
            update_fight(living)
        else
            update_gates(living)
            update_exit(living)
            show_hint()
        end
    end
    draw(living)
    -- Otherwise the upgrade tree does this.
    if wand_offer ~= nil and not ctx.proxy_opt.roguelite then
        wand_offer.update(player_fns.is_my_player_in_control() and ctx.my_player.entity or nil)
    end
end

return module
