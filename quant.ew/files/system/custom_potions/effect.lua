-- Runs every frame while somebody is covered in a custom potion, or has drunk it.
local entity = GetUpdatedEntityID()
local effect = EntityGetFirstComponentIncludingDisabled(entity, "GameEffectComponent")
CrossCall("ew_custom_potion", ComponentGetValue2(effect, "custom_effect_id"), EntityGetRootEntity(entity))
