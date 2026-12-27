local t = ...

local helpers = dofile("tests/helpers.lua")
local noErrors = helpers.noErrors

--- An epic chest of level 62 (gear score 70), a grey chest, a potion.
local function start(settings)
    local game = helpers.newGame()
    game.item(200, { level = 62, quality = 4 })
    game.item(201, { level = 20, quality = 0 })
    game.item(118, { level = 5, quality = 1, equipLoc = "" })
    game.env.JustBetterCharacterPaneDB = { settings = settings }
    local ns = game.load()
    return game, ns
end

--- What the addon added, one row after the other; the blank line that sets the rows apart is the first.
local function added(game, ...)
    return table.concat((game.hoverItem(...)), " / ")
end

t.test("gear gets its item level and gear score as two rows after a blank line", function()
    local game = start()
    t.equal(added(game, 200), "  / Item Level = 62 / Gear Score = 70", "the rows")
    t.equal(added(game, 118), "", "nothing for a potion")
    noErrors(game)
end)

t.test("the item level has the gear slots' colour, the gear score the colour of the item's quality", function()
    local game, ns = start()
    local _, colors = game.hoverItem(200)
    t.equal(colors["Gear Score"][1], 0.4, "red of an epic")
    t.equal(colors["Item Level"][1] ~= 0.4, true, "the item level by how high it is for the character")
    ns.db.settings.levelColor = "quality"
    _, colors = game.hoverItem(200)
    t.equal(colors["Item Level"][1], 0.4, "by quality with the setting")
    noErrors(game)
end)

t.test("an item level the game's tooltip names is not repeated", function()
    local game = start()
    t.equal(added(game, 200, { "Item Level 62", "Binds when picked up" }), "  / Gear Score = 70", "only the gear score")
    t.equal(added(game, 200, { "|cffffd100Item Level 62|r" }), "  / Gear Score = 70", "also when the line is coloured")
    noErrors(game)
end)

t.test("a gear score another addon has added is not repeated", function()
    local game = start()
    t.equal(added(game, 200, { "Item Level 62", "GearScore: 70" }), "", "TacoTip's wording")
    t.equal(added(game, 200, { "Item Level 62", "Gear Score 70" }), "", "two words")
    t.equal(added(game, 200, { "GS: 70" }), "  / Item Level = 62", "the short form, and no item level yet")
    t.equal(added(game, 200, { "ilvl: 62  GS: 70" }), "", "both in the short form")
    t.equal(added(game, 200, { " ", "Item Level", "Gear Score" }), "", "our own rows")
    t.equal(
        added(game, 200, { "Item Level 62", "Requires Level 60", "Logs: 3" }),
        "  / Gear Score = 70",
        "other lines do not count"
    )
    noErrors(game)
end)

t.test("gear that scores nothing gets its item level alone", function()
    local game = start()
    t.equal(added(game, 201), "  / Item Level = 20", "a grey item")
    t.equal(added(game, 201, { "Item Level 20" }), "", "and not even a blank line where the game names the level")
    noErrors(game)
end)

t.test("the settings switch the rows and the gear score off", function()
    local game, ns = start({ showGearScore = false })
    t.equal(added(game, 200), "  / Item Level = 62", "without the gear score")
    t.equal(added(game, 200, { "Item Level 62" }), "", "nothing left to add")
    ns.db.settings.showGearScore, ns.db.settings.showItemTooltip = true, false
    t.equal(added(game, 200), "", "switched off")
    noErrors(game)
end)

t.test("only the game's own tooltips are added to", function()
    local game = start()
    t.equal(added(game, 200, nil, { name = "SomeAddonScanTooltip" }), "", "another frame's tooltip")
    noErrors(game)
end)

t.test("an item the game hides gets nothing", function()
    local game = start()
    t.equal(added(game, 200, nil, nil, game.SECRET), "", "a hidden link")
    noErrors(game)
end)
