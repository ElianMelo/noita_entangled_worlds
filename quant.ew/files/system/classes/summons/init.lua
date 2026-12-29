-- The game's creatures are enemies: they give rewards, and shots of players fly to them.
local entity = GetUpdatedEntityID()
for _, tag in ipairs({ "enemy", "homing_target", "destruction_target" }) do
    EntityRemoveTag(entity, tag)
end
