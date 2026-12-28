local item_pickup_old = item_pickup

function item_pickup(entity_item, entity_who_picked, item_name)
    local wallet = EntityGetFirstComponent(entity_who_picked, "WalletComponent")
    local before = wallet and ComponentGetValue2(wallet, "money")
    item_pickup_old(entity_item, entity_who_picked, item_name)
    if before ~= nil then
        CrossCall("ew_roguelite_gold", entity_who_picked, ComponentGetValue2(wallet, "money") - before)
    end
end
