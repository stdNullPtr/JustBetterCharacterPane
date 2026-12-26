local t = ...

local GearScore = t.loadAddonFile("GearScore.lua", {}).GearScore

local function worn(level, quality, equipLoc)
    return { link = "item", itemLevel = level, quality = quality, equipLoc = equipLoc }
end

-- A level 60 paladin's gear with the score TacoTip 1.2.5 gave each item.
local PALADIN = {
    { 1, 60, 3, "INVTYPE_HEAD", 61 },
    { 2, 61, 3, "INVTYPE_NECK", 35 },
    { 3, 55, 4, "INVTYPE_SHOULDER", 46 },
    { 5, 61, 3, "INVTYPE_CHEST", 62 },
    { 6, 61, 3, "INVTYPE_WAIST", 46 },
    { 7, 61, 3, "INVTYPE_LEGS", 62 },
    { 8, 61, 3, "INVTYPE_FEET", 46 },
    { 9, 65, 3, "INVTYPE_WRIST", 37 },
    { 10, 60, 3, "INVTYPE_HAND", 45 },
    { 11, 60, 4, "INVTYPE_FINGER", 38 },
    { 12, 63, 3, "INVTYPE_FINGER", 36 },
    { 13, 65, 3, "INVTYPE_TRINKET", 37 },
    { 14, 63, 3, "INVTYPE_TRINKET", 36 },
    { 15, 65, 3, "INVTYPE_CLOAK", 37 },
    { 16, 47, 4, "INVTYPE_WEAPON", 53 },
    { 17, 60, 4, "INVTYPE_SHIELD", 68 },
    { 18, 65, 3, "INVTYPE_RELIC", 21 },
}

t.test("each item and the whole set score what TacoTip gives them", function()
    local items = {}
    for _, row in ipairs(PALADIN) do
        local slotId, level, quality, equipLoc, expected = unpack(row)
        t.equal(GearScore.item(level, quality, equipLoc), expected, "slot " .. slotId)
        items[slotId] = worn(level, quality, equipLoc)
    end
    t.equal(GearScore.total(items, false), 766, "total")
end)

t.test("poor, common and very low items score nothing, a legendary more than an epic", function()
    t.equal(GearScore.item(60, 0, "INVTYPE_CHEST"), 0, "poor")
    t.equal(GearScore.item(60, 1, "INVTYPE_CHEST"), 0, "common")
    t.equal(GearScore.item(5, 2, "INVTYPE_CHEST"), 0, "uncommon below the formula's start")
    t.equal(GearScore.item(60, 4, "INVTYPE_2HWEAPON"), 136, "epic two-hander")
    t.equal(GearScore.item(60, 5, "INVTYPE_2HWEAPON"), 177, "legendary two-hander")
    t.equal(GearScore.item(60, 4, "INVTYPE_BODY"), 0, "a shirt")
end)

t.test("a hunter's ranged weapon counts in full and the melee weapon little", function()
    local items = { [16] = worn(60, 3, "INVTYPE_2HWEAPON"), [18] = worn(60, 3, "INVTYPE_RANGED") }
    -- 122 for the two-hander, 19 for the bow.
    t.equal(GearScore.total(items, false), 141, "anyone else")
    t.equal(GearScore.total(items, true), 139, "a hunter: 122 x 0.3164 + 19 x 5.3224")
    items[18] = nil
    t.equal(GearScore.total(items, true), 122, "a hunter without a ranged weapon")
end)

t.test("there is no total for bare slots or while an item's data is missing", function()
    t.equal(GearScore.total({}, false), nil, "nothing worn")
    t.equal(GearScore.total({ [1] = { itemLevel = 60, quality = 3 } }, false), nil, "an empty slot")
    local items = { [1] = worn(60, 3, "INVTYPE_HEAD"), [5] = worn(nil, 3, "INVTYPE_CHEST") }
    t.equal(GearScore.total(items, false), nil, "a chest without its level")
end)

t.test("the colour steps up after every 200 points", function()
    local steps = { [1] = 1, [200] = 1, [201] = 2, [600] = 3, [766] = 4, [1000] = 5, [1001] = 6, [1900] = 7 }
    for score, step in pairs(steps) do
        t.equal(GearScore.step(score), step, "score " .. score)
    end
end)
