-- Some of the random potions are one of these.
-- The chance is filled in by custom_potions.lua, from settings of the lobby.
local CHANCE = 40

local CUSTOM_MATERIALS = { "ew_potion_jumpscare", "ew_potion_heal" }

local vanilla_init = init

local function has_material(potion)
    for _, var in ipairs(EntityGetComponent(potion, "VariableStorageComponent") or {}) do
        if ComponentGetValue2(var, "name") == "potion_material" then
            return true
        end
    end
    return false
end

function init(potion)
    local x, y = EntityGetTransform(potion)
    -- Like in the game, the same place always has the same potion.
    SetRandomSeed(x + 4021, y - 717)
    if Random(1, 100) <= CHANCE and not has_material(potion) then
        -- This is how the game picks the material of potions that aren't random.
        EntityAddComponent2(potion, "VariableStorageComponent", {
            name = "potion_material",
            value_string = CUSTOM_MATERIALS[Random(1, #CUSTOM_MATERIALS)],
        })
    end
    vanilla_init(potion)
end
