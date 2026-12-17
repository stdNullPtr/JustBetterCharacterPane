local t = ...

local function load()
    return t.loadAddonFile("LevelColor.lua", {}).LevelColor
end

-- Easy numbers instead of real colours: each stop is { n, n * 10, n * 100 }.
local PALETTE = { { 1, 10, 100 }, { 2, 20, 200 }, { 3, 30, 300 }, { 4, 40, 400 }, { 5, 50, 500 } }

local function near(actual, expected, label)
    if math.abs(actual - expected) > 1e-9 then
        error(("%s: expected %s, got %s"):format(label, tostring(expected), tostring(actual)), 2)
    end
end

t.test("each anchor lead gives its colour exactly", function()
    local LevelColor = load()
    for index, lead in ipairs(LevelColor.LEADS) do
        local red, green, blue = LevelColor.blend(lead, PALETTE)
        near(red, index, "red at lead " .. lead)
        near(green, index * 10, "green at lead " .. lead)
        near(blue, index * 100, "blue at lead " .. lead)
    end
end)

t.test("between two anchors the colour blends in proportion", function()
    local LevelColor = load()
    near((LevelColor.blend(-12.5, PALETTE)), 1.5, "halfway from grey to white")
    near((LevelColor.blend(-1, PALETTE)), 3.8, "four fifths from green to blue")
    near((LevelColor.blend(5, PALETTE)), 4.5, "halfway from blue to purple")
    near((LevelColor.blend(2, PALETTE)), 4.2, "item level 62 at level 60")
end)

t.test("beyond the ends the colour stays at the end", function()
    local LevelColor = load()
    near((LevelColor.blend(-40, PALETTE)), 1, "far outgrown")
    near((LevelColor.blend(32, PALETTE)), 5, "item level 92 at level 60")
end)

t.test("a higher item level never gets a worse colour", function()
    local LevelColor = load()
    local previous = 0
    for lead = -20, 35 do
        local red = LevelColor.blend(lead, PALETTE)
        if red < previous then
            error("colour went down at lead " .. lead)
        end
        previous = red
    end
end)

t.test("the anchors rise and there is a standard colour for each", function()
    local LevelColor = load()
    t.equal(#LevelColor.STANDARD, #LevelColor.LEADS, "one colour per anchor")
    for index = 2, #LevelColor.LEADS do
        t.equal(LevelColor.LEADS[index] > LevelColor.LEADS[index - 1], true, "anchor " .. index)
    end
end)

t.test("text is wrapped in the game's colour code", function()
    t.equal(load().wrap("60.5", 0, 0.44, 0.87), "|cff0070de60.5|r")
    t.equal(load().wrap("GS", 1, 1, 1), "|cffffffffGS|r")
end)
