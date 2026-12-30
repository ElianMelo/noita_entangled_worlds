-- This also happens when other players press the button, drops.lua sorts that out.
function interacting(player, bag)
    CrossCall("ew_open_drop_bag", player, bag)
end
