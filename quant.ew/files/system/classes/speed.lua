-- How fast the local player is, for everything that changes it while they hold something: horses and animal forms.

local speed = {}

-- The name is from when only horses did this, it's saved in players.
local STATE_VAR = "ew_riding"
local FIELDS = { "velocity_min_x", "velocity_max_x", "run_velocity", "fly_velocity_x" }

-- What was asked for in this frame.
local wanted

local function get_state_var(player)
    for _, var in ipairs(EntityGetComponentIncludingDisabled(player, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == STATE_VAR then
            return var
        end
    end
end

local function multiply_meta(component, fields, multiplier)
    for _, field in ipairs(fields) do
        local old = tonumber(ComponentGetMetaCustom(component, field))
        if old ~= nil then
            ComponentSetMetaCustom(component, field, old * multiplier)
        end
    end
end

-- What was changed is saved in the player, so it can be undone after the game was closed. Perks can change the same
-- values at any time, so they can't just be set to what they were before.
local function set(player, run, jump, fly)
    local component = EntityGetFirstComponentIncludingDisabled(player, "CharacterPlatformingComponent")
    if component == nil then
        return
    end
    local var = get_state_var(player)
    local new = string.format("%.4f %.4f %.4f", run, jump, fly)
    local old = var and ComponentGetValue2(var, "value_string") or "1.0000 1.0000 1.0000"
    if new == old then
        return
    end
    var = var or EntityAddComponent2(player, "VariableStorageComponent", { name = STATE_VAR })
    ComponentSetValue2(var, "value_string", new)
    local old_run, old_jump, old_fly = string.match(old, "(%S+) (%S+) (%S+)")
    -- The numbers that were saved are used, so that it's exactly the same when it's undone.
    run, jump, fly = string.match(new, "(%S+) (%S+) (%S+)")
    multiply_meta(component, FIELDS, run / old_run)
    multiply_meta(component, { "fly_speed_max_up" }, fly / old_fly)
    for field, multiplier in pairs({ jump_velocity_x = run / old_run, jump_velocity_y = jump / old_jump }) do
        ComponentSetValue2(component, field, ComponentGetValue2(component, field) * multiplier)
    end
end

-- How fast the player runs, how high they jump and how fast they fly up, compared to walking. Has to be called on every
-- frame while it should be like that.
function speed.want(run, jump, fly)
    wanted = { run, jump, fly }
end

function speed.update()
    local new = wanted or { 1, 1, 1 }
    wanted = nil
    local player = ctx.my_player.entity
    if player ~= nil and EntityGetIsAlive(player) then
        set(player, unpack(new))
    end
end

return speed
