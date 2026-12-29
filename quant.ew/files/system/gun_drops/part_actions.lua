-- Elements and attachments of guns. They are spells that change the shot after them.
local dir = "mods/quant.ew/files/system/gun_drops/"

local parts = dofile_once(dir .. "parts.lua")

local function add_part(part, sprite)
    table.insert(actions, {
        id = part.id,
        name = part.name,
        description = part.description or parts.describe(part),
        sprite = sprite,
        type = ACTION_TYPE_MODIFIER,
        spawn_level = "0",
        spawn_probability = "0",
        price = part.price or 100,
        mana = 0,
        custom_xml_file = part.card and dir .. part.card .. ".xml",
        action = function()
            if part.on_shot ~= nil then
                part.on_shot(c)
            end
            table.insert(parts.fitted, part.effects)
            draw_actions(1, true)
            table.remove(parts.fitted)
        end,
    })
end

for _, element in ipairs(parts.ELEMENTS) do
    add_part(element, "data/ui_gfx/gun_actions/" .. element.icon .. ".png")
end
for _, category in ipairs(parts.CATEGORIES) do
    for _, attachment in ipairs(parts.ATTACHMENTS[category.id]) do
        add_part(attachment, attachment.icon)
    end
end
