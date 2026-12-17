local _, ns = ...

local format = string.format

local Log = {}
Log.__index = Log
ns.Log = Log

--- @param store table
--- @param capacity integer
--- @param clock fun(): number
function Log.new(store, capacity, clock)
    store.entries = store.entries or {}
    store.head = store.head or 0
    -- A smaller capacity than last session: start over instead of leaving stale slots.
    if #store.entries > capacity or store.head > capacity then
        store.entries = {}
        store.head = 0
    end
    return setmetatable({ store = store, capacity = capacity, clock = clock }, Log)
end

function Log:add(level, topic, message, ...)
    if select("#", ...) > 0 then
        message = format(message, ...)
    end
    local store = self.store
    local head = store.head % self.capacity + 1
    store.entries[head] = format("%d|%s|%s|%s", self.clock(), level, topic, message)
    store.head = head
end

function Log:info(topic, message, ...)
    self:add("info", topic, message, ...)
end

function Log:warn(topic, message, ...)
    self:add("warn", topic, message, ...)
end

function Log:error(topic, message, ...)
    self:add("error", topic, message, ...)
end

function Log:tail(count)
    local entries = self.store.entries
    local total = #entries
    count = math.min(count or total, total)
    local lines = {}
    for offset = count - 1, 0, -1 do
        lines[#lines + 1] = entries[(self.store.head - 1 - offset) % total + 1]
    end
    return lines
end
