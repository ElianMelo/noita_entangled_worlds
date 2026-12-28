local item_pickup_old = item_pickup

function item_pickup(entity_item, entity_who_picked, item_name)
    item_pickup_old(entity_item, entity_who_picked, item_name)
    CrossCall("ew_roguelite_perk", entity_who_picked)
end
