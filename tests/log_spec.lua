local t = ...

local function newLog(capacity, store)
    local ns = t.loadAddonFile("Log.lua", {})
    local now = 100
    local log = ns.Log.new(store or {}, capacity, function()
        now = now + 1
        return now
    end)
    return log
end

t.test("log keeps lines in order with time, level and topic", function()
    local log = newLog(10)
    log:info("core", "loaded %s", "0.1.0")
    log:warn("aura", "missing")
    local lines = log:tail()
    t.equal(#lines, 2, "line count")
    t.equal(lines[1], "101|info|core|loaded 0.1.0")
    t.equal(lines[2], "102|warn|aura|missing")
end)

t.test("log overwrites the oldest lines at capacity", function()
    local log = newLog(3)
    for i = 1, 5 do
        log:info("n", tostring(i))
    end
    local lines = log:tail()
    t.equal(#lines, 3, "line count")
    t.equal(lines[1], "103|info|n|3")
    t.equal(lines[3], "105|info|n|5")
    t.equal(#log:tail(1), 1, "tail(1)")
    t.equal(log:tail(1)[1], "105|info|n|5")
end)

t.test("log does not treat a message without arguments as a format string", function()
    local log = newLog(3)
    log:info("n", "100% done")
    t.equal(log:tail()[1], "101|info|n|100% done")
end)

t.test("log continues from a saved store and resets when capacity shrank", function()
    local store = {}
    newLog(5, store):info("n", "first")
    local resumed = newLog(5, store)
    resumed:info("n", "second")
    t.equal(#resumed:tail(), 2, "resumed line count")

    local shrunk = newLog(1, store)
    t.equal(#shrunk:tail(), 0, "shrunk line count")
end)
