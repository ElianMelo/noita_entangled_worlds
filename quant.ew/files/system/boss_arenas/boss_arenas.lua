-- Optional boss fights. There is a gate next to every portal to a holy mountain, the fight starts once somebody has
-- stood at it for a moment. All living players are moved to an arena that is carved into the bricks next to the holy
-- mountain, and come back to where they were through a portal after the fight.
--
-- Everyone's game knows the whole state of the arenas: a fight is started by whoever stands at the gate, and the boss
-- is beaten as soon as anyone sees it die. Doing one of these things twice changes nothing.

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
local GATE_TAG = "ew_arena_gate"
for _, file in ipairs({ "teleport_liquid_powered", "teleport_boss_arena" }) do
    util.add_tag_to("data/entities/buildings/" .. file .. ".xml", PORTAL_TAG)
end

-- Where the ledge next to a portal is. The size is the one of rooms/gate.png.
local GATE_LEFT, GATE_TOP = 120, -86
local GATE_WIDTH, GATE_GROUND = 48, 40
local GATE_RADIUS = 34

local CHECK_INTERVAL = 10
-- How long somebody has to stand at a gate, in frames.
local COUNTDOWN = 240
-- The others aren't told again about it for this many frames.
local WARNING_INTERVAL = 600
local EXIT_COUNTDOWN = 90
-- The boss waits for everyone to arrive.
local BOSS_DELAY = 90
-- It comes back if it's missing for this long, for example because the world there wasn't loaded.
local BOSS_MISSING = 420
-- How much more health it has for every player after the first one.
local HEALTH_PER_PLAYER = 0.65
-- Players can't move while an arena is loading. They are brought back if it isn't there after this many frames.
local MAX_LOADING = 900
-- Bricks come back if the game of a teammate still has the old version of the place. It's checked this often whether
-- the room has to be carved again.
local CARVE_INTERVAL = 30
-- The world is synced in blocks of this size, so either all or nothing of one is wrong.
local BLOCK = 128
local SAMPLE_DISTANCE = 22
local HINT_DISTANCE = 260
-- How far the top edges of holy mountains in player_tether.lua are below the ones of the chunks they are in. The last
-- holy mountain isn't in that list.
local ROW_TO_HOLY_MOUNTAIN = 174
local LAST_ROW = 12800

local gui = GuiCreate()

-- All gates that are loaded: `arena`, and the position in front of it, `x` and `y`. A level has several portals side by
-- side, and every one of them has a gate to the same arena.
local gates = {}
-- `arena` that is being fought in, `since` when, `missing` frames without a boss, `health` it had, from 0 to 1.
local fight
-- Counts frames: somebody is at `gate`.
local gathering = { frames = 0 }
local last_warning = -WARNING_INTERVAL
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

-- Where players come back to. `name` is "way_back" for the gate, everyone knows that place, and "my_way_back" for where
-- the local player was.
local function save_way_back(name, arena, x, y)
    GlobalsSetValue(key(name, arena), math.floor(x) .. "," .. math.floor(y))
end

local function get_way_back(arena)
    for _, name in ipairs({ "my_way_back", "way_back" }) do
        local x, y = string.match(GlobalsGetValue(key(name, arena), ""), "^(-?%d+),(-?%d+)$")
        if x ~= nil then
            return tonumber(x), tonumber(y)
        end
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

---- Rooms

local function is_loaded(arena)
    local x, y = places.get_corner(arena)
    return DoesWorldExistAt(x, y, x + places.WIDTH, y + places.HEIGHT)
end

local function is_solid(x, y)
    return (RaytracePlatforms(x, y, x + 1, y))
end

-- Returns if there is space everywhere in the room. Platforms don't matter, they are much smaller than a block.
local function is_carved(arena)
    if GlobalsGetValue(key("room", arena), "") == "" then
        return false
    end
    local left, top = places.get_corner(arena)
    local blocks = {}
    for x = left + places.WALL + 6, left + places.WIDTH - places.WALL - 4, SAMPLE_DISTANCE do
        for y = top + places.WALL + 6, top + places.HEIGHT - places.WALL - 4, SAMPLE_DISTANCE do
            local id = math.floor(x / BLOCK) .. "," .. math.floor(y / BLOCK)
            local block = blocks[id] or { solid = 0, all = 0 }
            blocks[id] = block
            block.all = block.all + 1
            if is_solid(x, y) then
                block.solid = block.solid + 1
            end
        end
    end
    for _, block in pairs(blocks) do
        if block.solid > block.all / 2 then
            return false
        end
    end
    return true
end

local function carve(arena)
    local x, y = places.get_corner(arena)
    local room = dir .. "rooms/room_" .. arena
    -- The picture behind the room stays there, one is enough.
    local is_first = GlobalsGetValue(key("room", arena), "") == ""
    GlobalsSetValue(key("room", arena), "1")
    local background = is_first and room .. "_background.png" or ""
    LoadPixelScene(room .. ".png", "", x, y, background, true, true, {}, 50, true)
end

-- Moves the local player far away, and keeps them there until the world around them is loaded.
-- `arena` is nil if it isn't one. `on_failure` is called if there is no way to get there.
local function move_player(x, y, arena, on_failure)
    if is_moving then
        return
    end
    is_moving = true
    async(function()
        local carved_at
        local is_there = false
        for frame = 1, MAX_LOADING do
            local player = ctx.my_player.entity
            if not EntityGetIsAlive(player) then
                is_there = true
                break
            end
            EntitySetTransform(player, x, y)
            stop_falling(player)
            if arena == nil then
                local left, top = math.floor(x - 40), math.floor(y - 40)
                local is_ready = DoesWorldExistAt(left, top, left + 80, top + 80)
                if is_ready and frame > 5 and (is_ground_below(x, y) or frame > 60) then
                    is_there = true
                    break
                end
            elseif frame > 5 and is_loaded(arena) then
                if is_carved(arena) and is_ground_below(x, y) then
                    is_there = true
                    break
                elseif carved_at == nil or frame > carved_at + CARVE_INTERVAL then
                    carved_at = frame
                    carve(arena)
                end
            end
            wait(1)
        end
        is_moving = false
        if not is_there and on_failure ~= nil then
            on_failure()
        end
    end)
end

-- Everyone who can see the arena keeps it open, no matter whose version of the world the others get.
local function update_room()
    local arena = fight and fight.arena
    if arena == nil then
        local x, y = EntityGetTransform(ctx.my_player.entity)
        arena = x and places.get_arena_at(x, y)
    end
    if arena ~= nil and not is_moving and is_loaded(arena) and not is_carved(arena) then
        carve(arena)
    end
end

---- Fights

local function enter(arena)
    local x, y = places.get_start(arena, get_my_index(get_living_players()) or 1)
    move_player(x, y, arena, function()
        -- Better than staying inside of a wall.
        GamePrint("The boss arena didn't load, you are back where you were")
        set_fight(nil)
        local back_x, back_y = get_way_back(arena)
        move_player(back_x, back_y)
    end)
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.warn(arena)
    if fight == nil and not is_done(arena) then
        local name = ctx.rpc_player_data.name or "A teammate"
        GamePrintImportant(bosses[arena].name, name .. " opens the boss arena, everyone is pulled in")
    end
end

rpc.opts_reliable()
rpc.opts_everywhere()
function rpc.start_fight(arena, gate_x, gate_y)
    if fight ~= nil or is_done(arena) then
        return
    end
    save_way_back("way_back", arena, gate_x, gate_y + 8)
    set_fight(arena)
    GamePrintImportant(bosses[arena].name, "Beat the boss to get out of the arena")
    if is_living(ctx.my_player) then
        local x, y = EntityGetTransform(ctx.my_player.entity)
        if places.get_arena_at(x, y) == nil then
            save_way_back("my_way_back", arena, x, y)
        end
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
    local x, y = places.get_boss_start(arena)
    local entity = EntityLoad(boss.path, x, y)
    local new_game_plus = tonumber(SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")) or 0
    local health = boss.health
        / 25
        * (1 + HEALTH_PER_PLAYER * (players - 1))
        * (1 + new_game_plus)
        * math.max(1, ctx.proxy_opt.enemy_hp_scale or 1)
    util.set_ent_health(entity, { health * health_left, health })
    EntityLoad("data/entities/particles/teleportation_target.xml", x, y)
end

-- Creatures that the boss has called go away with it.
local function remove_enemies(arena)
    local x, y = places.get_center(arena)
    for _, entity in ipairs(EntityGetInRadiusWithTag(x, y, places.WIDTH, "enemy") or {}) do
        local enemy_x, enemy_y = EntityGetTransform(entity)
        if util.do_i_own(entity) and places.get_arena_at(enemy_x, enemy_y) == arena then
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
        -- The run ends if everyone died together with the boss.
        if
            ctx.cap.health.revive_at ~= nil
            and not is_living(ctx.my_player)
            and ctx.cap.health.is_anyone_alive()
        then
            local x, y = places.get_exit(arena)
            -- Hearts never move in the "revive where you died" mode.
            if ctx.cap.health.revive_at(x, y) and not ctx.proxy_opt.revive_on_spot then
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
    for arena = 1, places.get_amount() do
        if done[arena] == 1 then
            set_done(arena)
        end
        if (ways_back[arena] or "") ~= "" then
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
    for arena = 1, places.get_amount() do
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
    if depth ~= math.floor(depth) or depth + 1 > places.get_amount() then
        return
    end
    -- The last one doesn't lead straight down.
    if tether.get_depth(x, y + 400) > depth or (y > 12300 and y < 12900) then
        return depth + 1
    end
end

-- Holy mountains aren't at the same places in new game plus.
local function update_rows()
    local rows = {}
    for _, top in ipairs(tether.normal_hm_list()) do
        table.insert(rows, top - ROW_TO_HOLY_MOUNTAIN)
    end
    table.insert(rows, LAST_ROW)
    places.set_rows(rows)
end

local function find_gates()
    if new_game_plus ~= SessionNumbersGetValue("NEW_GAME_PLUS_COUNT") then
        -- It's another world now.
        new_game_plus = SessionNumbersGetValue("NEW_GAME_PLUS_COUNT")
        update_rows()
        shown_hint = {}
    end
    for _, portal in ipairs(EntityGetWithTag(PORTAL_TAG) or {}) do
        local x, y = EntityGetTransform(portal)
        local arena = get_arena_of_portal(x, y)
        if arena ~= nil and not is_done(arena) then
            local left, top = math.floor(x) + GATE_LEFT, math.floor(y) + GATE_TOP
            local gate_x, gate_y = left + GATE_WIDTH / 2, top + GATE_GROUND - 16
            local entities = EntityGetInRadiusWithTag(gate_x, gate_y, 20, GATE_TAG) or {}
            if #entities == 0 and DoesWorldExistAt(left, top, left + GATE_WIDTH, top + GATE_GROUND) then
                LoadPixelScene(dir .. "rooms/gate.png", "", left, top, "", true, true)
                EntityLoad(dir .. "gate.xml", gate_x, gate_y)
            end
        end
    end
    -- They are saved with the world, and one can be there while its portal isn't loaded. Everything that looks like a
    -- gate has to work, so only the gates themselves count here.
    gates = {}
    for _, entity in ipairs(EntityGetWithTag(GATE_TAG) or {}) do
        local x, y = EntityGetTransform(entity)
        local arena = get_arena_of_portal(x - GATE_LEFT - GATE_WIDTH / 2, y - GATE_TOP - GATE_GROUND + 16)
        if arena ~= nil and is_done(arena) then
            EntityKill(entity)
        elseif arena ~= nil then
            table.insert(gates, { arena = arena, x = x, y = y })
        end
    end
end

local function get_gate_at(x, y)
    for _, gate in ipairs(gates) do
        if (x - gate.x) ^ 2 + (y - gate.y) ^ 2 <= GATE_RADIUS * GATE_RADIUS then
            return gate
        end
    end
end

-- Returns the gate that somebody stands at, and who it is. It's the first of the living players if there are several, so
-- everyone who has the gates loaded agrees on that.
local function find_open_gate(living)
    for _, peer_id in ipairs(living) do
        local x, y = EntityGetTransform(ctx.players[peer_id].entity)
        local gate = x and get_gate_at(x, y)
        if gate then
            return gate, peer_id
        end
    end
end

-- The list of gates is new every time.
local function is_same_gate(a, b)
    return a ~= nil and b ~= nil and a.arena == b.arena and a.x == b.x and a.y == b.y
end

local function update_gates(living)
    local gate, opened_by = find_open_gate(living)
    if gate == nil or is_moving or not is_same_gate(gathering.gate, gate) then
        gathering = { gate = gate, frames = 0 }
        if gate ~= nil and opened_by == ctx.my_id and GameGetFrameNum() - last_warning > WARNING_INTERVAL then
            last_warning = GameGetFrameNum()
            rpc.warn(gate.arena)
        end
        return
    end
    gathering.frames = gathering.frames + CHECK_INTERVAL
    if gathering.frames >= COUNTDOWN and opened_by == ctx.my_id then
        gathering = { frames = 0 }
        rpc.start_fight(gate.arena, gate.x, gate.y)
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
        move_player(back_x, back_y)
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
    for _, gate in ipairs(gates) do
        if is_on_screen(gate.x, gate.y) then
            local status = #living > 1 and "Stand here, everyone is pulled in" or "Stand here"
            if is_same_gate(gathering.gate, gate) then
                status = "The fight starts in " .. seconds_left(gathering.frames, COUNTDOWN)
            end
            draw_label(gate.x, gate.y - 20, { bosses[gate.arena].name, status })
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
    for _, gate in ipairs(gates) do
        if not shown_hint[gate.arena] and x ~= nil and (gate.x - x) ^ 2 + (gate.y - y) ^ 2 < HINT_DISTANCE ^ 2 then
            shown_hint[gate.arena] = true
            GamePrint("There is a boss arena at the red gate. Everyone is pulled in when somebody stands there")
        end
    end
end

function module.on_world_update()
    local living = get_living_players()
    if GameGetFrameNum() % CARVE_INTERVAL == 14 then
        update_room()
    end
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

ctx.cap.boss_arenas = {
    is_fighting = function()
        return fight ~= nil
    end,
}

return module
