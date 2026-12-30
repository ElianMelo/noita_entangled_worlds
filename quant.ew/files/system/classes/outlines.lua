-- Summoned creatures look like the enemies of the game, so they get a glowing line around them. It's drawn from the
-- pictures of the game when it starts: every frame of every animation gets one more pixel at each side, only the line
-- is in the new picture. It's a second sprite of the creature that is animated like the first one.
-- Nothing breaks if this doesn't work, the creatures only have no line then.

local dir = "mods/quant.ew/files/system/classes/"
local info = dofile_once(dir .. "info.lua")

local nxml = dofile_once("mods/quant.ew/files/lib/nxml.lua")

local outlines = {}

-- Red, green and blue, from 0 to 255.
local COLOR = { 0x5C, 0xFF, 0x7A }
-- Pixels that are almost transparent don't belong to the creature.
local MIN_ALPHA = 100
-- One pixel for the line at each side, and one between the frames.
local SPACE = 3

local SPRITE = [[
    <SpriteComponent
        _tags="character"
        _enabled="1"
        alpha="1"
        image_file="%s"
        offset_x="0"
        offset_y="0"
        z_index="-1"
        next_rect_animation=""
        rect_animation="walk"
        emissive="1">
    </SpriteComponent>
</Entity>
]]

local function get_alpha(color)
    -- Colors are 0xAABBGGRR, they can be negative for Lua.
    return math.floor(color % 2 ^ 32 / 2 ^ 24)
end

-- Not all numbers with the highest bit arrive as they should, so it's tried first.
local function get_line_color(image)
    local color = COLOR[1] + COLOR[2] * 2 ^ 8 + COLOR[3] * 2 ^ 16
    local opaque = color + 0xFF * 2 ^ 24
    ModImageSetPixel(image, 0, 0, opaque)
    local is_right = ModImageGetPixel(image, 0, 0) % 2 ^ 32 == opaque
    ModImageSetPixel(image, 0, 0, 0)
    return is_right and opaque or color + 0x7F * 2 ^ 24
end

local function read_animations(tree)
    local animations = {}
    for element in tree:each_of("RectAnimation") do
        local function get(name, default)
            return tonumber(element:get(name)) or default
        end
        local shrink = get("shrink_by_one_pixel", 0)
        table.insert(animations, {
            name = element:get("name"),
            x = get("pos_x", 0),
            y = get("pos_y", 0),
            count = get("frame_count", 1),
            per_row = math.max(1, get("frames_per_row", 1)),
            step_x = get("frame_width", 1),
            step_y = get("frame_height", 1),
            w = get("frame_width", 1) - shrink,
            h = get("frame_height", 1) - shrink,
            wait = element:get("frame_wait") or "0.1",
            loop = element:get("loop") or "1",
        })
    end
    return animations
end

local function draw_frame(source, target, color, animation, from_x, from_y, to_x, to_y)
    local w, h = animation.w, animation.h
    local is_solid = {}
    for y = 0, h - 1 do
        for x = 0, w - 1 do
            if from_x + x < source.w and from_y + y < source.h then
                local pixel = ModImageGetPixel(source.id, from_x + x, from_y + y)
                is_solid[(y + 1) * (w + 2) + x + 1] = get_alpha(pixel) >= MIN_ALPHA
            end
        end
    end
    for y = 0, h + 1 do
        for x = 0, w + 1 do
            local i = y * (w + 2) + x
            local is_next = (x > 0 and is_solid[i - 1])
                or (x <= w and is_solid[i + 1])
                or is_solid[i - w - 2]
                or is_solid[i + w + 2]
            if is_next and not is_solid[i] then
                ModImageSetPixel(target, to_x + x, to_y + y, color)
            end
        end
    end
end

-- Creates the files `result`.png and `result`.xml, those exist only while the game runs.
function outlines.draw(sprite_file, result)
    local tree = nxml.parse_file(sprite_file)
    local animations = read_animations(tree)
    assert(#animations > 0, "no animations")

    -- All frames of an animation are in one row. Several animations can have the same frames.
    local rows = {}
    local width, height = 1, 0
    for _, animation in ipairs(animations) do
        local id = table.concat({ animation.x, animation.y, animation.w, animation.h, animation.per_row }, ",")
        local row = rows[id] or { y = height, animation = animation, count = 0 }
        if rows[id] == nil then
            rows[id] = row
            table.insert(rows, row)
            height = height + animation.h + SPACE
        end
        row.count = math.max(row.count, animation.count)
        width = math.max(width, animation.count * (animation.w + SPACE))
        animation.row = row
    end

    local source = {}
    source.id, source.w, source.h = ModImageMakeEditable(tree:get("filename"), 0, 0)
    assert(source.id ~= nil and source.id ~= 0 and source.w > 0, "no picture")
    local target = ModImageMakeEditable(result .. ".png", width, height)
    assert(target ~= nil and target ~= 0, "no new picture")
    local color = get_line_color(target)
    for _, row in ipairs(rows) do
        local animation = row.animation
        for i = 0, row.count - 1 do
            local from_x = animation.x + i % animation.per_row * animation.step_x
            local from_y = animation.y + math.floor(i / animation.per_row) * animation.step_y
            draw_frame(source, target, color, animation, from_x, from_y, i * (animation.w + SPACE), row.y)
        end
    end

    local lines = {
        string.format(
            '<Sprite filename="%s.png" offset_x="%s" offset_y="%s" default_animation="%s">',
            result,
            (tonumber(tree:get("offset_x")) or 0) + 1,
            (tonumber(tree:get("offset_y")) or 0) + 1,
            tree:get("default_animation") or animations[1].name
        ),
    }
    for _, animation in ipairs(animations) do
        local text = '<RectAnimation name="%s" pos_x="0" pos_y="%d" frame_count="%d" frame_width="%d" '
            .. 'frame_height="%d" frame_wait="%s" frames_per_row="%d" loop="%s" shrink_by_one_pixel="1"></RectAnimation>'
        table.insert(
            lines,
            string.format(
                text,
                animation.name,
                animation.row.y,
                animation.count,
                animation.w + SPACE,
                animation.h + SPACE,
                animation.wait,
                animation.count,
                animation.loop
            )
        )
    end
    table.insert(lines, "</Sprite>")
    ModTextFileSetContent(result .. ".xml", table.concat(lines, "\n"))
end

-- Has to be called while the game starts, pictures can't be created later.
function outlines.add_to_summons()
    if ModImageMakeEditable == nil then
        return
    end
    for _, summon in ipairs(info.SUMMONS) do
        local result = dir .. "outlines/" .. summon.file
        local is_done, problem = pcall(function()
            outlines.draw(summon.sprite, result)
            local file = info.get_creature_file(summon)
            local content = ModTextFileGetContent(file)
            local sprite = string.format(SPRITE, result .. ".xml")
            local changed, count = string.gsub(content, "</Entity>%s*$", function()
                return sprite
            end)
            assert(count == 1, "no end")
            ModTextFileSetContent(file, changed)
        end)
        if not is_done then
            print("No outline for " .. summon.file .. ": " .. tostring(problem))
        end
    end
end

return outlines
