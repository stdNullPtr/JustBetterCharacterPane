local t = ...

local helpers = dofile("tests/helpers.lua")
local noErrors = helpers.noErrors

local BACKPACK = 0

--- A backpack with an epic chest of level 62, a potion, a bag and an empty slot.
local function start(settings)
    local game = helpers.newGame()
    local window = game.bagWindow(BACKPACK, 5)
    game.item(200, { level = 62, quality = 4 })
    game.item(118, { level = 5, quality = 1, equipLoc = "" })
    game.item(4500, { level = 55, quality = 2, equipLoc = "INVTYPE_BAG" })
    game.putInBag(BACKPACK, 1, 200)
    game.putInBag(BACKPACK, 2, 118, 5)
    game.putInBag(BACKPACK, 3, 4500)
    game.env.JustBetterCharacterPaneDB = { settings = settings }
    local ns = game.load()
    return game, window, ns
end

local function textOf(game, window, slot)
    local shown = game.bagText(window, slot)
    return shown and shown.text or nil
end

t.test("gear in a bag gets its item level, nothing else gets anything", function()
    local game, window = start()
    window:UpdateItems()
    local chest = game.bagText(window, 1)
    t.equal(chest.text, "62", "the chest")
    t.equal(chest.outline, "THICKOUTLINE", "drawn like the number on a gear slot")
    t.equal(game.bagText(window, 2), nil, "the potion")
    t.equal(game.bagText(window, 3), nil, "the bag")
    t.equal(game.bagText(window, 4), nil, "the empty slot")
    noErrors(game)
end)

t.test("the number follows the item in the slot", function()
    local game, window = start()
    window:UpdateItems()
    game.item(201, { level = 47 })
    game.putInBag(BACKPACK, 1, 201)
    window:UpdateItems()
    t.equal(textOf(game, window, 1), "47", "another item")
    game.putInBag(BACKPACK, 1, 118)
    window:UpdateItems()
    t.equal(textOf(game, window, 1), "", "a potion where gear was")
    game.putInBag(BACKPACK, 1, nil)
    game.putInBag(BACKPACK, 4, 200)
    window:UpdateItems()
    t.equal(textOf(game, window, 1), "", "the emptied slot")
    t.equal(textOf(game, window, 4), "62", "the slot the item went to")
    noErrors(game)
end)

t.test("the number has the colour the gear slots would give it", function()
    local game, window, ns = start({ levelColor = "quality" })
    window:UpdateItems()
    t.equal(game.bagText(window, 1).color[1], 0.4, "red of an epic, by quality")
    ns.Options.change(ns.Options.find("colorByQuality"), false)
    t.equal(game.bagText(window, 1).color[1] ~= 0.4, true, "by level once the setting changes")
    noErrors(game)
end)

t.test("the setting takes the numbers away and brings them back", function()
    local game, window, ns = start()
    window:UpdateItems()
    ns.Options.change(ns.Options.find("showBagLevel"), false)
    t.equal(textOf(game, window, 1), "", "switched off")
    window:UpdateItems()
    t.equal(textOf(game, window, 1), "", "and still off after an update")
    ns.Options.change(ns.Options.find("showBagLevel"), true)
    t.equal(textOf(game, window, 1), "62", "switched on")
    noErrors(game)
end)

t.test("an item whose link is on its way gets its number when it arrives", function()
    local game, window = start()
    game.item(202, { level = 58, linkless = true })
    game.putInBag(BACKPACK, 5, 202)
    window:UpdateItems()
    t.equal(game.bagText(window, 5), nil, "nothing yet")
    game.items[202].linkless = false
    game.runTimers()
    t.equal(textOf(game, window, 5), "58", "after the next look")
    noErrors(game)
end)

t.test("another addon's item level on the buttons makes ours stay away", function()
    local game, window = start()
    window:UpdateItems()
    t.equal(textOf(game, window, 1), "62", "ours at first")
    -- The other addon draws after us, on a frame of its own over the button.
    local theirs = game.env.CreateFrame("Frame", nil, window.buttons[1]):CreateFontString()
    theirs:SetText("|cffa335ee62|r")
    game.runTimers()
    t.equal(textOf(game, window, 1), "", "ours gone on the next frame")
    game.item(201, { level = 47 })
    game.putInBag(BACKPACK, 4, 201)
    window:UpdateItems()
    t.equal(game.bagText(window, 4), nil, "and none for a new item")
    local said = false
    for _, line in ipairs(game.logged("info")) do
        said = said or line:find("another addon shows item levels", 1, true) ~= nil
    end
    t.equal(said, true, "the log says why")
    noErrors(game)
end)

t.test("other text on a button does not count as an item level", function()
    local game, window = start()
    window:UpdateItems()
    local button = window.buttons[1]
    -- A stack count that happens to read the same, and another addon's text that reads something else.
    button.Count.shown = true
    button.Count:SetText("62")
    button:CreateFontString():SetText("BoE")
    game.runTimers()
    window:UpdateItems()
    game.runTimers()
    t.equal(textOf(game, window, 1), "62", "ours stays")
    noErrors(game)
end)

t.test("a client without the expected bag windows gets no numbers and no errors", function()
    local game = helpers.newGame()
    game.load()
    noErrors(game)
end)
