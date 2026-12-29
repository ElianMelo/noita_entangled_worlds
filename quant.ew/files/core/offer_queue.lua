-- Offers that a player hasn't taken yet. They are saved with the world, so they are still there after a restart.

local offer_queue = {}
offer_queue.__index = offer_queue

function offer_queue.new(name)
    return setmetatable({ name = name }, offer_queue)
end

-- `stage` is how far the player had got, later offers can be better.
function offer_queue:add(stage)
    local number = (tonumber(GlobalsGetValue(self.name .. "_count", "0")) or 0) + 1
    GlobalsSetValue(self.name .. "_count", tostring(number))
    local pending = GlobalsGetValue(self.name, "")
    local entry = number .. ":" .. (stage or 0)
    GlobalsSetValue(self.name, pending == "" and entry or pending .. "," .. entry)
end

-- Returns the number and the stage of the oldest offer. Every offer has its own number, the first one is 1.
function offer_queue:get()
    -- There is no stage in offers of older versions.
    local number, stage = string.match(GlobalsGetValue(self.name, ""), "^(%d+):?(%d*)")
    if number ~= nil then
        return tonumber(number), tonumber(stage) or 0
    end
end

-- Has to be called once the oldest offer has been taken.
function offer_queue:remove()
    GlobalsSetValue(self.name, string.match(GlobalsGetValue(self.name, ""), "^[^,]*,(.+)$") or "")
end

return offer_queue
