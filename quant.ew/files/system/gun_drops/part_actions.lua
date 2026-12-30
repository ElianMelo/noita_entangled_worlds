-- Elements and attachments of guns. They are spells that change the shot after them.
local parts = dofile_once("mods/quant.ew/files/system/gun_drops/parts.lua")

for _, element in ipairs(parts.ELEMENTS) do
    table.insert(actions, parts.get_action(element, "data/ui_gfx/gun_actions/" .. element.icon .. ".png"))
end
for _, category in ipairs(parts.CATEGORIES) do
    for _, attachment in ipairs(parts.ATTACHMENTS[category.id]) do
        table.insert(actions, parts.get_action(attachment, attachment.icon))
    end
end
