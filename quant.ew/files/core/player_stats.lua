-- Changes of players that several systems need, like the upgrade tree and classes.

local stats = {}

local DAMAGE_TYPES = {
    "melee",
    "projectile",
    "explosion",
    "electricity",
    "fire",
    "drill",
    "slice",
    "ice",
    "physics_hit",
    "radioactive",
    "poison",
}

function stats.add_shared_health(amount)
    local health = ctx.cap.health
    health.set_max_health(health.max_health() + amount)
    health.set_health(health.health() + amount)
end

function stats.add_gold(amount)
    local wallet = EntityGetFirstComponentIncludingDisabled(ctx.my_player.entity, "WalletComponent")
    if wallet ~= nil then
        ComponentSetValue2(wallet, "money", ComponentGetValue2(wallet, "money") + amount)
    end
end

function stats.add_max_health(player, amount)
    if ctx.proxy_opt.game_mode == "shared_health" then
        -- Everyone has the same health, the host keeps it.
        if ctx.is_host then
            stats.add_shared_health(amount)
        end
        return
    end
    local hp, max_hp, has_hp = util.get_ent_health(player)
    if has_hp then
        util.set_ent_health(player, { hp + amount, max_hp + amount })
    end
end

-- Heals by a part of max health. Returns if there was something to heal.
function stats.heal(player, percent)
    local hp, max_hp, has_hp = util.get_ent_health(player)
    if not has_hp or hp <= 0 or hp >= max_hp then
        return false
    end
    -- With shared health, the damage system notices the change and tells the host.
    util.set_ent_health(player, { math.min(max_hp, hp + max_hp * percent / 100) })
    return true
end

function stats.reduce_damage(player, percent)
    local damage_model = EntityGetFirstComponentIncludingDisabled(player, "DamageModelComponent")
    if damage_model == nil then
        return
    end
    for _, damage_type in ipairs(DAMAGE_TYPES) do
        local multiplier = ComponentObjectGetValue2(damage_model, "damage_multipliers", damage_type)
        if multiplier ~= nil then
            ComponentObjectSetValue2(
                damage_model,
                "damage_multipliers",
                damage_type,
                multiplier * (1 - percent / 100)
            )
        end
    end
end

function stats.increase_meta(player, component_name, fields, percent)
    local component = EntityGetFirstComponentIncludingDisabled(player, component_name)
    if component == nil or percent == 0 then
        return
    end
    for _, field in ipairs(fields) do
        local old = tonumber(ComponentGetMetaCustom(component, field))
        if old ~= nil then
            ComponentSetMetaCustom(component, field, old * (1 + percent / 100))
        end
    end
end

-- Different for every player, unless they should start with the same things.
function stats.get_seed()
    if ctx.proxy_opt.same_loadout then
        return 0, 0
    end
    -- Same parts of the id as in ew_per_peer_seed, but small enough to be a position in the world.
    local x = tonumber(string.sub(ctx.my_id, 8, 12), 16) or 0
    local y = tonumber(string.sub(ctx.my_id, 12), 16) or 0
    return x % 1999, y % 1997
end

-- Everyone's game has to do it for a shot, so that they agree on the damage.
function stats.multiply_damage(projectile_component, multiplier)
    if multiplier == 1 then
        return
    end
    -- Negative damage is healing.
    local own = ComponentGetValue2(projectile_component, "damage")
    if own > 0 then
        ComponentSetValue2(projectile_component, "damage", own * multiplier)
    end
    for _, damage_type in ipairs(DAMAGE_TYPES) do
        local typed = ComponentObjectGetValue2(projectile_component, "damage_by_type", damage_type)
        if typed ~= nil and typed > 0 then
            ComponentObjectSetValue2(projectile_component, "damage_by_type", damage_type, typed * multiplier)
        end
    end
    local explosion = ComponentObjectGetValue2(projectile_component, "config_explosion", "damage")
    if explosion ~= nil and explosion > 0 then
        ComponentObjectSetValue2(projectile_component, "config_explosion", "damage", explosion * multiplier)
    end
end

return stats
