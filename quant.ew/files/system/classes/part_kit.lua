-- What parts of melee weapons and parts of horses have in common, staffs of druids use it too. They are sold in the
-- same shop as attachments of guns, so kits have the same functions as gun_drops/parts.lua. Used by spells too, there
-- can't be anything from the rest of the mod.

local part_kit = {}

-- `texts` is a list of { effect, text, other text if the value is negative }, the most important ones are first.
local function describe(texts, part)
    local result = {}
    for _, text in ipairs(texts) do
        local value = part.effects[text[1]]
        if value ~= nil then
            if text[3] ~= nil then
                table.insert(result, string.format(value > 0 and text[2] or text[3], math.abs(value)))
            else
                table.insert(result, string.format(text[2], value))
            end
        end
    end
    return table.concat(result, ", ")
end

-- `kit` already has its CATEGORIES and ATTACHMENTS. `prefix` is what ids of its spells start with, they have to be
-- different from ids of other spells.
function part_kit.finish(kit, prefix, icons, texts)
    -- See weapon_lock.lua.
    kit.TAKES_ALL_SPELLS = true
    for category, attachments in pairs(kit.ATTACHMENTS) do
        for _, attachment in ipairs(attachments) do
            attachment.category = category
            attachment.icon = icons .. string.lower(attachment.id) .. ".png"
            attachment.id = prefix .. attachment.id
            attachment.description = describe(texts, attachment)
            -- The spell of the weapon needs to know which effects are from elements, those are done in items.lua.
            attachment.effects.is_melee = true
        end
    end

    function kit.describe(part)
        return describe(texts, part)
    end

    function kit.get_attachment(action_id)
        for _, attachments in pairs(kit.ATTACHMENTS) do
            for _, attachment in ipairs(attachments) do
                if attachment.id == action_id then
                    return attachment
                end
            end
        end
    end
    return kit
end

return part_kit
