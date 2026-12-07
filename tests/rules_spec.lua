local t = ...

local function load()
    return t.loadAddonFile("Rules.lua", {}).Rules
end

t.test("armor slots that take an enchant, arcanum or kit expect one", function()
    local Rules = load()
    for _, kind in ipairs({ "HEAD", "NECK", "BACK", "CHEST", "WRIST", "HANDS", "LEGS", "FEET", "OFFHAND" }) do
        t.equal(Rules.expectsEnchant(kind, false, false), true, kind)
    end
end)

t.test("slots that take nothing, or only resistance mantles, expect none", function()
    local Rules = load()
    for _, kind in ipairs({ "SHOULDER", "WAIST", "FINGER", "TRINKET" }) do
        t.equal(Rules.expectsEnchant(kind, false, false), false, kind)
    end
    t.equal(Rules.expectsEnchant(nil, false, false), false, "shirt or tabard")
end)

t.test("the ranged slot expects a scope on bows, guns and crossbows only", function()
    local Rules = load()
    t.equal(Rules.expectsEnchant("RANGED", true, false), true, "bow")
    t.equal(Rules.expectsEnchant("RANGED", false, false), false, "wand, thrown weapon or relic")
end)

t.test("a fishing pole in the main hand expects no enchant", function()
    local Rules = load()
    t.equal(Rules.expectsEnchant("MAINHAND", false, false), true, "weapon")
    t.equal(Rules.expectsEnchant("MAINHAND", false, true), false, "fishing pole")
end)

t.test("the player's own choice replaces the default", function()
    local Rules = load()
    t.equal(Rules.expectsEnchant("SHOULDER", false, false, { SHOULDER = true }), true, "switched on")
    t.equal(Rules.expectsEnchant("NECK", false, false, { NECK = false }), false, "switched off")
    t.equal(Rules.expectsEnchant("RANGED", false, false, { RANGED = true }), false, "still no scope on a wand")
end)

t.test("every gear slot id has a kind with a default", function()
    local Rules = load()
    for slotId = 1, 18 do
        local kind = Rules.kindOfSlot[slotId]
        if slotId == 4 then
            t.equal(kind, nil, "shirt")
        else
            t.equal(type(Rules.defaults[kind]), "boolean", "slot " .. slotId)
        end
    end
end)
