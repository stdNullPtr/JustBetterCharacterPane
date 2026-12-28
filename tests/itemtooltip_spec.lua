local t = ...

local helpers = dofile("tests/helpers.lua")
local noErrors = helpers.noErrors

--- An epic chest of level 62 (gear score 70), a grey chest, a potion.
local function start(settings, prepare)
    local game = helpers.newGame()
    game.item(200, { level = 62, quality = 4 })
    game.item(201, { level = 20, quality = 0 })
    game.item(118, { level = 5, quality = 1, equipLoc = "" })
    game.env.JustBetterCharacterPaneDB = { settings = settings }
    if prepare then
        prepare(game)
    end
    local ns = game.load()
    return game, ns
end

--- The tooltip's lines below the item's name, top to bottom.
local function below(game, ...)
    return table.concat(game.hoverItem(...), " / ")
end

t.test("gear gets its item level and gear score right below its name", function()
    local game = start()
    t.equal(
        below(game, 200, { native = { "Soulbound", "Sell Price: 3" } }),
        "Item Level 62 / Gear Score 70 / Soulbound / Sell Price: 3",
        "above the game's own lines"
    )
    t.equal(below(game, 118, { native = { "Use: Restores health." } }), "Use: Restores health.", "nothing for a potion")
    noErrors(game)
end)

t.test("an item level the game's tooltip names is not repeated", function()
    local game = start()
    t.equal(
        below(game, 200, { native = { "Item Level 62", "Soulbound" } }),
        "Gear Score 70 / Item Level 62 / Soulbound",
        "only the gear score"
    )
    t.equal(
        below(game, 200, { native = { "|cffffd100Item Level 62|r" } }),
        "Gear Score 70 / Item Level 62",
        "also when the line is coloured"
    )
    noErrors(game)
end)

t.test("gear that scores nothing gets its item level alone", function()
    local game = start()
    t.equal(below(game, 201, { native = { "Soulbound" } }), "Item Level 20 / Soulbound", "a grey item")
    t.equal(below(game, 201, { native = { "Item Level 20" } }), "Item Level 20", "nothing where the game names it")
    noErrors(game)
end)

t.test("a figure another addon adds is left to that addon from then on", function()
    local game = start()
    t.equal(
        below(game, 200, { addons = { "GearScore: 70" } }),
        "Item Level 62 / Gear Score 70 / GearScore: 70",
        "seen once beside ours"
    )
    t.equal(below(game, 200, { addons = { "GearScore: 70" } }), "Item Level 62 / GearScore: 70", "then only theirs")
    t.equal(below(game, 200, { addons = { "ilvl: 62" } }), "Item Level 62 / ilvl: 62", "an item level, seen once")
    t.equal(below(game, 200, { addons = { "ilvl: 62" } }), "ilvl: 62", "then nothing of ours is left")
    local said = 0
    for _, line in ipairs(game.logged("info")) do
        said = said + (line:find("another addon adds", 1, true) and 1 or 0)
    end
    t.equal(said, 2, "the log says why, once for each figure")
    noErrors(game)
end)

t.test("other lines of other addons do not count as figures", function()
    local game = start()
    below(game, 200, { native = { "Requires Level 60" }, addons = { "Logs: 3", "Auction 12" } })
    t.equal(below(game, 200), "Item Level 62 / Gear Score 70", "ours stay")
    noErrors(game)
end)

t.test("the settings switch the lines and the gear score off", function()
    local game, ns = start({ showGearScore = false })
    t.equal(below(game, 200), "Item Level 62", "without the gear score")
    t.equal(below(game, 200, { native = { "Item Level 62" } }), "Item Level 62", "nothing left to add")
    ns.db.settings.showGearScore, ns.db.settings.showItemTooltip = true, false
    t.equal(below(game, 200), "", "switched off")
    noErrors(game)
end)

t.test("a client that does not tell of single lines gets the lines at the foot", function()
    local game = start(nil, function(game)
        game.withoutLineCalls()
    end)
    t.equal(
        below(game, 200, { native = { "Soulbound" } }),
        "Soulbound / Item Level 62 / Gear Score 70",
        "below the game's lines"
    )
    t.equal(
        below(game, 200, { native = { "Item Level 62" }, addons = { "GS: 70" } }),
        "Item Level 62 / GS: 70",
        "and only what is not there yet"
    )
    noErrors(game)
end)

t.test("the data of the tooltip shown before is not taken for the new item's", function()
    local game = start()
    below(game, 201)
    t.equal(
        below(game, 200, { native = { "Soulbound" }, stale = true }),
        "Soulbound / Item Level 62 / Gear Score 70",
        "the new item's figures, at the foot"
    )
    noErrors(game)
end)

t.test("a recipe's tooltip gets the figures of what it makes below that item's name", function()
    local game = start(nil, function(game)
        game.item(300, { level = 55, quality = 1, equipLoc = "", name = "Pattern: Item 200" })
    end)
    t.equal(
        below(game, 300, { makes = 200, native = { "Requires Leatherworking (250)" } }),
        "Item 200 / Item Level 62 / Gear Score 70 / Requires Leatherworking (250)",
        "not below the recipe's own name"
    )
    t.equal(
        below(game, 300, { makes = 200, native = { "Item Level 62" } }),
        "Item 200 / Gear Score 70 / Item Level 62",
        "an item level the game names is not repeated"
    )
    t.equal(
        below(game, 300, { makes = 200, makesUntold = true, native = { "Requires Leatherworking (250)" } }),
        "Item 200 / Requires Leatherworking (250)",
        "nothing where the game does not tell of the made item's name"
    )
    t.equal(below(game, 200), "Item Level 62 / Gear Score 70", "the made item's own tooltip is as before")
    for _, line in ipairs(game.logged("info")) do
        t.equal(line:find("another addon adds", 1, true), nil, "no other addon is seen in it")
    end
    noErrors(game)
end)

t.test("a recipe's tooltip gets nothing at the foot", function()
    local game = start(nil, function(game)
        game.item(300, { level = 55, quality = 1, equipLoc = "", name = "Pattern: Item 200" })
        game.withoutLineCalls()
    end)
    t.equal(
        below(game, 300, { makes = 200, native = { "Requires Leatherworking (250)" } }),
        "Item 200 / Requires Leatherworking (250)",
        "the figures would read as the recipe's"
    )
    noErrors(game)
end)

t.test("a line that only mentions the words is not taken for a figure", function()
    local game = start()
    below(
        game,
        200,
        { native = { "Requires Item Level 50" }, addons = { "GearQuest Score: 55", "Best gear score ever" } }
    )
    t.equal(below(game, 200), "Item Level 62 / Gear Score 70", "ours stay")
    noErrors(game)
end)

t.test("restricted tooltip data is left alone", function()
    local game = start()
    t.equal(below(game, 200, { native = { "Soulbound" }, restricted = true }), "Soulbound", "nothing added")
    noErrors(game)
end)

t.test("only the game's own tooltips are added to", function()
    local game = start()
    t.equal(below(game, 200, { tooltip = { name = "SomeAddonScanTooltip" } }), "", "another frame's tooltip")
    noErrors(game)
end)

t.test("an item the game hides gets nothing", function()
    local game = start()
    t.equal(below(game, 200, { link = game.SECRET }), "", "a hidden link")
    noErrors(game)
end)
