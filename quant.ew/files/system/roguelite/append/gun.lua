-- Wands of all players wait less between shots, and recharge faster.

local function faster(frames)
    if reflecting or frames == nil or frames <= 0 or not EntityHasTag(GetUpdatedEntityID(), "ew_peer") then
        return frames
    end
    local percent = tonumber(GlobalsGetValue("ew_roguelite_cast_speed", "0")) or 0
    return math.floor(frames * (1 - percent / 100))
end

local register_action_old = register_action
function register_action(state)
    local wait = state.fire_rate_wait
    state.fire_rate_wait = faster(wait)
    register_action_old(state)
    state.fire_rate_wait = wait
end

local start_reload_old = StartReload
function StartReload(frames)
    start_reload_old(faster(frames))
end
