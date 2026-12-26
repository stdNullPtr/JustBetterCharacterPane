local t = ...

local helpers = dofile("tests/helpers.lua")
local dressedGame, noErrors = helpers.dressedGame, helpers.noErrors

local CHEST = 5
local ANNA, BEN = "Player-1-000A", "Player-1-000B"

local function start(settings)
    local game = dressedGame()
    game.levels.mouseover, game.averages.mouseover = 60, 57
    game.wear("mouseover", CHEST, 200)
    game.env.JustBetterCharacterPaneDB = { settings = settings }
    local ns = game.load()
    return game, ns
end

--- Lets time pass, then runs the timer if there is one.
local function wait(game, seconds)
    game.now = game.now + seconds
    return game.runTimers()
end

local function lines(game)
    return game.plain(table.concat(game.tooltip.lines, "\n"))
end

t.test("a player the mouse rests on gets one line when the gear arrives", function()
    local game = start()
    game.pointAt(ANNA)
    t.equal(lines(game), "", "nothing yet")
    t.equal(#game.inspects, 0, "nothing asked yet")
    wait(game, 0.3)
    t.equal(table.concat(game.inspects, " "), ANNA, "asked once")
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "ilvl: 57.0  GS: 70", "the line")

    game.pointAt(nil)
    t.equal(game.plain(game.pointAt(ANNA)[1]), "ilvl: 57.0  GS: 70", "at once the next time")
    t.equal(wait(game, 10), 0, "with no timer")
    t.equal(#game.inspects, 1, "and no second request")
    noErrors(game)
end)

t.test("sweeping over a crowd asks for no one and keeps one timer", function()
    local game = start()
    for i = 1, 40 do
        game.pointAt("Player-1-" .. i)
        t.equal(#game.timers, 1, "timers after player " .. i)
        if i % 10 == 0 then
            wait(game, 0.05)
        end
    end
    game.pointAt(nil)
    wait(game, 0.3)
    t.equal(#game.timers, 0, "the timer ends with the mouse off everyone")
    t.equal(#game.inspects, 0, "requests")
    noErrors(game)
end)

t.test("requests are half a second apart, also after someone else's", function()
    local game = start()
    game.guids.target = BEN
    game.env.NotifyInspect("target")
    game.pointAt(ANNA)
    wait(game, 0.4)
    t.equal(#game.inspects, 1, "still waiting after the other request")
    game.fire("INSPECT_READY", BEN)
    wait(game, 0.1)
    t.equal(game.inspects[2], ANNA, "asked half a second after it")
    noErrors(game)
end)

t.test("a request from elsewhere is left two seconds for its answer", function()
    local game = start()
    game.guids.target = BEN
    game.env.NotifyInspect("target")
    game.pointAt(ANNA)
    for _ = 1, 3 do
        wait(game, 0.5)
    end
    t.equal(#game.inspects, 1, "not replaced while it is unanswered")
    wait(game, 0.5)
    t.equal(game.inspects[2], ANNA, "given up on after two seconds")
    noErrors(game)
end)

t.test("a late answer to our own request does not end the wait for someone else's", function()
    local game = start()
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.guids.target = BEN
    game.env.NotifyInspect("target")
    game.fire("INSPECT_READY", ANNA)
    game.pointAt("Player-1-000C")
    wait(game, 0.5)
    t.equal(#game.inspects, 2, "the other request is still unanswered")
    game.fire("INSPECT_READY", BEN)
    wait(game, 0.5)
    t.equal(game.inspects[3], "Player-1-000C", "asked after its answer")
    noErrors(game)
end)

t.test("a player read by the inspect window needs no request of ours", function()
    local game = start()
    game.window("Inspect")
    game.guids.target, game.env.InspectFrame.unit = ANNA, "target"
    game.worn.target, game.averages.target, game.levels.target = game.worn.mouseover, 57, 60
    game.env.NotifyInspect("target")
    game.fire("INSPECT_READY", ANNA)
    t.equal(game.plain(game.pointAt(ANNA)[1] or ""), "ilvl: 57.0  GS: 70", "the line at once")
    t.equal(#game.inspects, 1, "only the window's request")
    noErrors(game)
end)

t.test("gear is not read in combat, what is known stays", function()
    local game = start()
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.combat = true
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "", "an answer during combat")
    game.combat = false
    game.pointAt("Player-1-0001")
    game.now = game.now + 301
    game.combat = true
    t.equal(#game.pointAt("Player-1-0001"), 1, "the own line, though old")
    noErrors(game)
end)

t.test("late items are dropped when the game holds another player by then", function()
    local game = start()
    game.item(500, { cached = false })
    game.wear("mouseover", CHEST, 500)
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    game.fire("INSPECT_READY", BEN)
    game.items[500].cached = true
    game.fire("ITEM_DATA_LOAD_RESULT", 500, true)
    t.equal(lines(game), "", "no line from the wrong gear")
    noErrors(game)
end)

t.test("an answer that comes after the mouse has left is kept but not shown", function()
    local game = start()
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.pointAt(BEN)
    game.guids.target, game.worn.target, game.averages.target = ANNA, game.worn.mouseover, 57
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "", "not in the other player's tooltip")
    t.equal(game.plain(game.pointAt(ANNA)[1] or ""), "ilvl: 57.0  GS: 70", "known when the mouse is back")
    noErrors(game)
end)

t.test("a tooltip that no longer shows the player is left alone", function()
    local game = start()
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.tooltip.data = nil
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "", "no line")
    noErrors(game)
end)

t.test("nothing is asked in combat, out of reach or while the inspect window is in use", function()
    local game = start()
    game.combat = true
    game.pointAt(ANNA)
    t.equal(#game.timers, 0, "in combat not even a timer")
    game.combat = false

    game.pointAt(ANNA)
    game.combat = true
    wait(game, 0.3)
    t.equal(#game.inspects, 0, "combat began while waiting")
    game.combat = false

    game.unreachable.mouseover = true
    game.pointAt(ANNA)
    wait(game, 0.3)
    t.equal(#game.inspects, 0, "out of reach")
    game.unreachable.mouseover = nil

    game.now = game.now + 10
    game.window("Inspect")
    game.pointAt(ANNA)
    wait(game, 0.3)
    t.equal(#game.inspects, 0, "the window is open")

    game.now = game.now + 10
    game.env.InspectFrame:Hide()
    game.guids.target, game.env.InspectFrame.unit = ANNA, "target"
    game.pointAt(ANNA)
    wait(game, 0.3)
    t.equal(#game.inspects, 0, "the window waits for the same player")

    game.now = game.now + 10
    game.env.InspectFrame.unit = nil
    game.pointAt(ANNA)
    wait(game, 0.3)
    t.equal(#game.inspects, 1, "afterwards it is asked")
    noErrors(game)
end)

t.test("a player who could not be read is not asked for again at once", function()
    local game = start()
    game.worn.mouseover = nil
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "", "no gear arrived")
    game.pointAt(ANNA)
    t.equal(#game.timers, 0, "left alone")
    game.now = game.now + 5
    game.pointAt(ANNA)
    wait(game, 0.3)
    t.equal(#game.inspects, 2, "asked again later")
    noErrors(game)
end)

t.test("items that still have to load are waited for, once", function()
    local game = start()
    game.item(500, { cached = false, quality = 4 })
    game.wear("mouseover", CHEST, 500)
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "", "not before the item is there")
    game.fire("ITEM_DATA_LOAD_RESULT", 999, true)
    t.equal(lines(game), "", "another item says nothing")
    game.items[500].cached = true
    game.fire("ITEM_DATA_LOAD_RESULT", 500, true)
    t.equal(lines(game), "ilvl: 57.0  GS: 68", "the line")

    game.item(501, { cached = false })
    game.wear("mouseover", CHEST, 501)
    game.pointAt(BEN)
    wait(game, 1)
    game.fire("INSPECT_READY", BEN)
    game.fire("ITEM_DATA_LOAD_RESULT", 501, false)
    game.fire("ITEM_DATA_LOAD_RESULT", 501, false)
    t.equal(lines(game), "", "an item that never loads leaves no line")
    noErrors(game)
end)

t.test("a worn item that has no link yet does not pass for an empty slot", function()
    local game = start()
    game.item(500, { cached = false, linkless = true, quality = 4 })
    game.wear("mouseover", 1, 500)
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "", "no line for half the gear")
    t.equal(game.requested[500], true, "the item was requested")
    game.items[500].cached, game.items[500].linkless = true, false
    game.fire("ITEM_DATA_LOAD_RESULT", 500, true)
    t.equal(lines(game), "ilvl: 57.0  GS: 138", "the line for all of it")
    noErrors(game)
end)

t.test("a player the game finds no unit for is read through the mouse", function()
    local game = start()
    game.env.UnitTokenFromGUID = function() end
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "ilvl: 57.0  GS: 70", "the line")
    noErrors(game)
end)

t.test("a player whose answer was lost is asked for again without a long wait", function()
    local game = start()
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.pointAt(nil)
    game.fire("INSPECT_READY", ANNA)
    game.now = game.now + 1
    game.pointAt(ANNA)
    wait(game, 0.3)
    t.equal(#game.inspects, 2, "asked again")
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "ilvl: 57.0  GS: 70", "the line")
    noErrors(game)
end)

t.test("old gear is shown and asked for again", function()
    local game = start()
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    game.now = game.now + 301
    game.averages.mouseover = 60
    game.pointAt(ANNA)
    t.equal(lines(game), "ilvl: 57.0  GS: 70", "what was known")
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    t.equal(#game.tooltip.lines, 1, "no second line")
    t.equal(game.plain(game.pointAt(ANNA)[1]), "ilvl: 60.0  GS: 70", "the new figures")
    noErrors(game)
end)

t.test("the own character needs no request and follows a change of gear", function()
    local game = start()
    game.averages.player = 61.3
    t.equal(game.plain(game.pointAt("Player-1-0001")[1]), "ilvl: 61.3  GS: 356", "own gear")
    game.worn.player[1] = nil
    game.fire("PLAYER_EQUIPMENT_CHANGED", 1, true)
    t.equal(game.plain(game.pointAt("Player-1-0001")[1]), "ilvl: 61.3  GS: 286", "without the epic")
    t.equal(#game.inspects, 0, "requests")
    noErrors(game)
end)

t.test("creatures and hidden units get nothing", function()
    local game = start()
    t.equal(#game.pointAt("Creature-0-1"), 0, "a creature")
    t.equal(#game.pointAt(game.SECRET), 0, "a hidden unit")
    t.equal(#game.timers, 0, "timers")
    noErrors(game)
end)

t.test("the switches decide what the line shows", function()
    local game, ns = start({ showGearScore = false })
    game.pointAt(ANNA)
    wait(game, 0.3)
    game.fire("INSPECT_READY", ANNA)
    t.equal(lines(game), "ilvl: 57.0", "without the gear score")
    ns.db.settings.showGearScore = true
    ns.ApplySettings()
    t.equal(game.plain(game.pointAt(ANNA)[1]), "ilvl: 57.0  GS: 70", "with it")
    ns.db.settings.showTooltip = false
    t.equal(#game.pointAt(ANNA), 0, "switched off")
    noErrors(game)
end)
