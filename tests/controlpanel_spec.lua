-- The control panel, the minimap button and the addon's page in the game's Settings window, run
-- against the stand-in game client the way a player uses them: by the labels on screen.
local t = ...

local helpers = dofile("tests/helpers.lua")
local dressedGame, noErrors, redOf = helpers.dressedGame, helpers.noErrors, helpers.redOf

local HEAD = 1

--- A dressed character with the addon loaded, the character pane open and the control panel
--- opened by its slash command.
local function gameWithPanel(prepare)
    local game = dressedGame()
    if prepare then
        prepare(game)
    end
    local ns = game.load()
    game.window("Character"):Show()
    game.env.SlashCmdList.JUSTBETTERCHARACTERPANE("options")
    return game, ns
end

local function slash(game, text)
    game.env.SlashCmdList.JUSTBETTERCHARACTERPANE(text)
end

-- The window -----------------------------------------------------------------------------------

t.test("the control panel lists every setting under three headers", function()
    local game = gameWithPanel()
    local panel = game.panel()
    t.equal(panel.TitleContainer.TitleText.text, "JustBetter Character Pane", "the window's title")
    t.equal(
        table.concat(game.panelRows(), "\n"),
        table.concat({
            "[Item level]",
            "[x] In each slot",
            "[ ] Coloured by quality",
            "[x] Average of the worn gear",
            "[Enchants]",
            "[x] Beside each slot",
            "[x] Mark missing enchants",
            "[ ] Below the level cap too",
            "[x] Head",
            "[x] Neck",
            "[ ] Shoulder",
            "[x] Back",
            "[x] Chest",
            "[x] Wrist",
            "[x] Hands",
            "[x] Legs",
            "[x] Feet",
            "[x] Main Hand",
            "[x] Off Hand",
            "[x] Ranged",
            "[General]",
            "Text size: 10",
            "[x] Minimap button",
        }, "\n"),
        "the window"
    )
    -- The slot switches have their own line above them, and the window its Defaults button.
    game.control("Slots that should have an enchant")
    t.equal(game.control("Defaults").kind, "Button", "the Defaults button")
    noErrors(game)
end)

t.test("every control of the control panel explains itself in a tooltip", function()
    local game = gameWithPanel()
    -- One of each kind: switches, a slot's switch, the slider's row, the button.
    local labels = { "In each slot", "Coloured by quality", "Head", "Text size", "Minimap button", "Defaults" }
    for _, label in ipairs(labels) do
        local tooltip = game.hover(game.control(label))
        t.equal(tooltip.shown, true, label .. ": tooltip shown")
        t.equal(tooltip.lines[1], label, label .. ": its name")
        t.equal(type(tooltip.lines[2]) == "string" and #tooltip.lines[2] > 20, true, label .. ": what it does")
    end
    noErrors(game)
end)

t.test("/jbcp options opens and closes the control panel, and its close button closes it", function()
    local game = dressedGame()
    game.load()
    t.equal(game.panel(), nil, "not built before it is wanted")
    slash(game, "options")
    t.equal(game.panel():IsShown(), true, "opened")
    slash(game, "options")
    t.equal(game.panel():IsShown(), false, "closed")
    slash(game, "options")
    local close
    for _, child in ipairs(game.panel().children) do
        if child.template == "UIPanelCloseButtonNoScripts" then
            close = child
        end
    end
    game.click(close)
    t.equal(game.panel():IsShown(), false, "closed by its button")
    -- Opening, closing, opening and closing again, with Blizzard's sounds for a window.
    t.equal(table.concat(game.sounds, " "), "850 851 850 851", "sounds")
    noErrors(game)
end)

t.test("the control panel opens right of the screen's centre and remembers where it is dragged", function()
    local game, ns = gameWithPanel()
    local panel = game.panel()
    local point = panel.points[1]
    t.equal(point[1] .. " " .. point[3], "LEFT CENTER", "anchored by its left edge to the screen's centre")
    t.equal(point[2], game.env.UIParent, "on the screen")
    t.equal(point[4], 40, "clear of the centre")

    -- The client anchors a dragged frame where it was dropped.
    game.drag(panel, 0, 0, function()
        panel.points = { { "TOPLEFT", game.env.UIParent, "TOPLEFT", 300, -200 } }
    end)
    t.equal(panel.moving, false, "let go")
    t.equal(ns.db.window.point .. " " .. ns.db.window.x .. " " .. ns.db.window.y, "TOPLEFT 300 -200", "saved")
    noErrors(game)

    local later = gameWithPanel(function(fresh)
        fresh.env.JustBetterCharacterPaneDB = { window = ns.db.window }
    end)
    local saved = later.panel().points[1]
    t.equal(saved[1] .. " " .. saved[4] .. " " .. saved[5], "TOPLEFT 300 -200", "opens where it was left")
    noErrors(later)
end)

t.test("a client that lacks a template the window needs gets a message, once, and no window", function()
    local game = dressedGame()
    game.missingTemplates.DefaultPanelTemplate = true
    game.load()
    slash(game, "options")
    slash(game, "options")
    local messages = 0
    for _, line in ipairs(game.printed) do
        if line:find("could not be built", 1, true) then
            messages = messages + 1
        end
    end
    t.equal(messages, 1, "told once")
    t.equal(#game.logged("error"), 1, "the reason is in the log")
end)

t.test("a client without Blizzard's slider gets the window without the text size", function()
    local game = gameWithPanel(function(fresh)
        fresh.env.MinimalSliderWithSteppersMixin = nil
    end)
    local rows = table.concat(game.panelRows(), "\n")
    t.equal(rows:find("Text size", 1, true), nil, "no slider")
    t.equal(rows:find("[x] Minimap button", 1, true) ~= nil, true, "the rest is there")
    t.equal(#game.logged("warn"), 1, "one warning")
    noErrors(game)
end)

t.test("the window uses the game's own slot names and ours where the game has none", function()
    local game = gameWithPanel(function(fresh)
        fresh.env.INVTYPE_HEAD = "Kopf"
        fresh.env.INVTYPE_NECK = nil
    end)
    local rows = game.panelRows()
    t.equal(rows[9], "[x] Kopf", "the game's word")
    t.equal(rows[10], "[x] Neck", "our word")
    noErrors(game)
end)

-- The settings ---------------------------------------------------------------------------------

t.test("the switches for item level, enchant and missing enchants show at once", function()
    local game = gameWithPanel()
    t.equal(game.shown("CharacterHeadSlot").level, "62", "item level, before")

    game.choose("In each slot", false)
    t.equal(game.shown("CharacterHeadSlot").level, "", "item level off")
    t.equal(game.shown("CharacterNeckSlot").enchant, "+6 SP", "the enchant stays")
    game.choose("In each slot", true)
    t.equal(game.shown("CharacterHeadSlot").level, "62", "item level on again")

    -- The enchant text and the marker for a missing one have a switch each.
    game.choose("Beside each slot", false)
    t.equal(game.shown("CharacterNeckSlot").enchant, "", "enchant off")
    t.equal(game.shown("CharacterHeadSlot").enchant, "No enchant", "the marker stays")
    game.choose("Mark missing enchants", false)
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "marker off")
    game.choose("Beside each slot", true)
    t.equal(game.shown("CharacterNeckSlot").enchant, "+6 SP", "enchant on again")
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "and still no marker")
    -- Blizzard's sounds for a check box: off, on, off, off, on (after the window's opening).
    t.equal(table.concat(game.sounds, " "), "850 857 856 857 857 856", "sounds")
    noErrors(game)
end)

t.test("the level cap switch and the slot switches decide where a missing enchant is marked", function()
    local game, ns = gameWithPanel(function(fresh)
        fresh.levels.player = 59
    end)
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "level 59")
    game.choose("Below the level cap too", true)
    t.equal(game.shown("CharacterHeadSlot").enchant, "No enchant", "level 59 with the switch on")

    game.choose("Head", false)
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "head no longer expected")
    t.equal(ns.db.settings.slots.HEAD, false, "the choice is saved")
    game.choose("Head", true)
    t.equal(game.shown("CharacterHeadSlot").enchant, "No enchant", "head expected again")
    -- Back to the addon's own choice: nothing is kept, so the slot follows the addon from here on.
    t.equal(ns.db.settings.slots.HEAD, nil, "nothing saved for the addon's own choice")

    game.wear("player", 3, 204)
    game.env.PaperDollItemSlotButton_Update(game.env.CharacterShoulderSlot)
    t.equal(game.shown("CharacterShoulderSlot").enchant, "", "shoulders are not expected")
    game.choose("Shoulder", true)
    t.equal(game.shown("CharacterShoulderSlot").enchant, "No enchant", "shoulders expected by choice")
    t.equal(ns.db.settings.slots.SHOULDER, true, "that choice is saved")
    noErrors(game)
end)

t.test("the colour switch and /jbcp color are one setting, and the open window follows the command", function()
    local game = gameWithPanel()
    -- The head is level 62 on a level 60 character: between blue (0.3) and purple (0.4) by level.
    t.equal(redOf(game, "CharacterHeadSlot"), 0.32, "by level")
    local switch = game.choose("Coloured by quality", true)
    t.equal(redOf(game, "CharacterHeadSlot"), 0.4, "by quality: an epic")
    slash(game, "color level")
    t.equal(redOf(game, "CharacterHeadSlot"), 0.32, "by level again")
    t.equal(switch:GetChecked(), false, "the window shows what the command set")
    noErrors(game)
end)

t.test("the text size slider resizes the slots' text and the inspect window's badge", function()
    local game, ns = gameWithPanel()
    local host = game.window("Inspect")
    game.env.InspectFrame.unit = "target"
    game.levels.target = 60
    game.averages.target = 55
    game.loaded.Blizzard_InspectUI = true
    game.fire("ADDON_LOADED", "Blizzard_InspectUI")
    game.wear("target", HEAD, 200)
    host:Show()

    local function sizes()
        local holder = game.env.CharacterHeadSlot.children[1]
        local badge
        for _, child in ipairs(host.children) do
            if child.fontStrings[2] and child.fontStrings[1].points[1][2] == game.env.InspectTrinket1Slot then
                badge = child
            end
        end
        return table.concat({
            holder.fontStrings[1].font[2],
            holder.fontStrings[2].font[2],
            badge.fontStrings[1].font[2],
            badge.fontStrings[2].font[2],
        }, " ")
    end
    t.equal(sizes(), "11 10 14 10", "item level, enchant, badge figure, badge label")
    game.choose("Text size", 13)
    t.equal(sizes(), "14 13 17 13", "after the slider")
    t.equal(ns.db.settings.fontSize, 13, "saved")
    -- A slider hands over whatever it is at; only whole sizes are kept.
    game.choose("Text size", 11.6)
    t.equal(ns.db.settings.fontSize, 12, "a whole size")
    t.equal(game.panelRows()[22], "Text size: 12", "the number beside the slider")
    noErrors(game)
end)

t.test("the average's switch takes the section away and brings it back", function()
    local game = gameWithPanel(function(fresh)
        fresh.averages.player = 58.5
    end)
    t.equal(game.section().value, "58.5", "the section, before")
    t.equal(game.section().listTop, -77, "the list starts below the section")

    game.choose("Average of the worn gear", false)
    t.equal(game.section().value, "", "no number")
    t.equal(game.section().listTop, -8, "the list has its room back")
    game.choose("Average of the worn gear", true)
    t.equal(game.section().value, "58.5", "the number again")
    t.equal(game.section().listTop, -77, "and the section's room")
    noErrors(game)
end)

t.test("an average switched off at start-up gets its section when it is switched on", function()
    local game = gameWithPanel(function(fresh)
        fresh.averages.player = 58.5
        fresh.env.JustBetterCharacterPaneDB = { settings = { showAverage = false } }
    end)
    t.equal(game.section(), nil, "no section at first")
    t.equal(game.control("Average of the worn gear"):GetChecked(), false, "the switch shows it is off")
    game.choose("Average of the worn gear", true)
    t.equal(game.section().value, "58.5", "built and filled")
    noErrors(game)
end)

t.test("a setting that does not change is neither logged nor applied again", function()
    local game = gameWithPanel()
    local function changes()
        local count = 0
        for _, line in ipairs(game.logged("info")) do
            if line:find("|options|", 1, true) and line:find(" -> ", 1, true) then
                count = count + 1
            end
        end
        return count
    end
    -- A slider being dragged hands over the same whole size many times.
    game.choose("Text size", 10.2)
    game.choose("Text size", 10.4)
    t.equal(changes(), 0, "nothing changed")
    game.choose("Text size", 12)
    t.equal(changes(), 1, "one change")
    noErrors(game)
end)

t.test("the Defaults button puts every listed setting back and the controls show it", function()
    local game, ns = gameWithPanel()
    local before = table.concat(game.panelRows(), "\n")
    game.choose("In each slot", false)
    game.choose("Coloured by quality", true)
    game.choose("Text size", 14)
    game.choose("Shoulder", true)
    game.choose("Head", false)
    game.choose("Minimap button", false)
    ns.db.settings.minimapAngle = 90
    game.click(game.control("Defaults"))

    local settings = ns.db.settings
    t.equal(settings.showItemLevel, true, "item level")
    t.equal(settings.levelColor, "level", "colour")
    t.equal(settings.fontSize, 10, "text size")
    t.equal(settings.minimapButton, true, "minimap button")
    t.equal(next(settings.slots), nil, "no slot choice left")
    t.equal(table.concat(game.panelRows(), "\n"), before, "the window shows the defaults")
    t.equal(game.shown("CharacterHeadSlot").level, "62", "and so does the character pane")
    -- Where the button stands is not a listed setting.
    t.equal(settings.minimapAngle, 90, "the button stays where it was dragged")
    noErrors(game)
end)

-- The minimap button ---------------------------------------------------------------------------

--- Where the button's centre is from the minimap's, rounded.
local function offsetOf(button)
    local point = button.points[1]
    return ("%s %s %.0f %.0f"):format(point[1], point[3], point[4], point[5])
end

t.test("the minimap button stands on the minimap's edge and opens and closes the control panel", function()
    local game = dressedGame()
    game.load()
    local button = game.minimapButton()
    t.equal(button:IsShown(), true, "shown")
    t.equal(button.points[1][2], game.env.Minimap, "on the minimap")
    -- 225 degrees is the lower left; the minimap is 140 across and the button sits 5 outside it.
    t.equal(offsetOf(button), "CENTER CENTER -53 -53", "lower left of the edge")

    local tooltip = game.hover(button)
    t.equal(tooltip.lines[1], "JustBetter Character Pane", "tooltip: the addon")
    t.equal(#tooltip.lines, 3, "tooltip: click and drag")

    game.click(button)
    t.equal(game.panel():IsShown(), true, "a click opens the window")
    game.click(button)
    t.equal(game.panel():IsShown(), false, "another closes it")
    noErrors(game)
end)

t.test("the minimap button is dragged round the minimap's edge and stays there", function()
    local game = dressedGame()
    local ns = game.load()
    local button = game.minimapButton()
    -- The minimap's centre is at 500, 400: let go straight above it.
    game.drag(button, 500, 700)
    t.equal(ns.db.settings.minimapAngle, 90, "the angle is saved")
    t.equal(offsetOf(button), "CENTER CENTER 0 75", "at the top of the edge")
    t.equal(button.scripts.OnUpdate, nil, "nothing runs per frame once it is let go")
    noErrors(game)

    local later = dressedGame()
    later.env.JustBetterCharacterPaneDB = { settings = { minimapAngle = 90 } }
    later.load()
    t.equal(offsetOf(later.minimapButton()), "CENTER CENTER 0 75", "there again after a reload")
    noErrors(later)
end)

t.test("the minimap button's switch hides it and brings it back", function()
    local game = gameWithPanel()
    local button = game.minimapButton()
    game.choose("Minimap button", false)
    t.equal(button:IsShown(), false, "hidden")
    game.choose("Minimap button", true)
    t.equal(button:IsShown(), true, "back")
    noErrors(game)

    local hidden = dressedGame()
    hidden.env.JustBetterCharacterPaneDB = { settings = { minimapButton = false } }
    hidden.load()
    t.equal(hidden.minimapButton():IsShown(), false, "hidden from the start when switched off")
    noErrors(hidden)
end)

t.test("on a minimap another addon made square the button follows the square's edge", function()
    local game = dressedGame()
    game.env.GetMinimapShape = function()
        return "SQUARE"
    end
    game.env.JustBetterCharacterPaneDB = { settings = { minimapAngle = 45 } }
    local ns = game.load()
    local button = game.minimapButton()
    t.equal(offsetOf(button), "CENTER CENTER 75 75", "in the corner")
    ns.db.settings.minimapAngle = 0
    ns.ApplySettings()
    t.equal(offsetOf(button), "CENTER CENTER 75 0", "on the right edge")
    noErrors(game)
end)

t.test("a client without a minimap frame gets no button, and a warning in the log", function()
    local game = dressedGame()
    game.env.Minimap = nil
    game.load()
    t.equal(game.minimapButton(), nil, "no button")
    t.equal(#game.logged("warn"), 1, "one warning")
    game.env.SlashCmdList.JUSTBETTERCHARACTERPANE("options")
    t.equal(game.panel():IsShown(), true, "the window still opens by its command")
    noErrors(game)
end)

-- The page in the game's Settings window -------------------------------------------------------

t.test("the addon's page in the game's Settings window holds one button, which opens the control panel", function()
    local game = dressedGame()
    game.load()
    local page = game.page()
    t.equal(page.name, "JustBetter Character Pane", "the page's name")
    t.equal(page.inAddOnList, true, "listed under AddOns")
    t.equal(#page.rows, 1, "one row")
    t.equal(page.rows[1].name .. ": " .. page.rows[1].buttonText, "Settings: Open the control panel", "the button")
    t.equal(#page.rows[1].tooltip > 20, true, "it says what it opens")
    t.equal(game.delegatedCalls, 0, "a client without CreateSecureDelegate makes the row directly")

    t.equal(game.panel(), nil, "the window is not built before it is wanted")
    game.pressPageButton()
    t.equal(game.panel():IsShown(), true, "the button opens the window")
    game.pressPageButton()
    t.equal(game.panel():IsShown(), true, "pressed again, the window stays")
    noErrors(game)
end)

t.test("where the client has CreateSecureDelegate the page's button is made through it", function()
    local game = dressedGame()
    game.withSecureDelegate()
    game.load()
    t.equal(#game.page().rows, 1, "one row")
    t.equal(game.delegatedCalls, 1, "made through the delegate")
    noErrors(game)
end)

t.test("a secure delegate that hands nothing back is given up on, and the page has its button", function()
    local game = dressedGame()
    game.withSecureDelegate(true)
    game.load()
    t.equal(#game.page().rows, 1, "one row")
    t.equal(game.page().rows[1].buttonText, "Open the control panel", "the button")
    t.equal(#game.logged("warn"), 1, "one warning")
    noErrors(game)
end)

t.test("a client without the settings button gets a line on the page saying how the window opens", function()
    local game = dressedGame()
    game.env.CreateSettingsButtonInitializer = nil
    game.load()
    t.equal(#game.page().rows, 1, "one row")
    t.equal(game.page().rows[1].name:find("type /jbcp.", 1, true) ~= nil, true, "the note names the command")
    noErrors(game)
end)

t.test("a client without the Settings functions gets no page, and the window still opens", function()
    local game = dressedGame()
    game.env.Settings = nil
    game.load()
    game.window("Character"):Show()
    t.equal(game.page(), nil, "no page")
    t.equal(game.shown("CharacterHeadSlot").level, "62", "the display works without it")
    t.equal(#game.logged("warn"), 1, "one warning")
    game.env.SlashCmdList.JUSTBETTERCHARACTERPANE("options")
    t.equal(game.panel():IsShown(), true, "the window")
    noErrors(game)
end)

t.test("/jbcp alone opens and closes the control panel, and /jbcp help lists the commands", function()
    local game = dressedGame()
    game.load()
    slash(game, "")
    t.equal(game.panel():IsShown(), true, "opened")
    slash(game, "")
    t.equal(game.panel():IsShown(), false, "closed")
    local before = #game.printed
    slash(game, "help")
    t.equal(#game.printed > before + 3, true, "the commands are listed")
    t.equal(game.panel():IsShown(), false, "and the window stays as it was")
    noErrors(game)
end)

t.test("an addon that gathers minimap buttons can find ours by its name and take it over", function()
    local game = gameWithPanel()
    local button = game.minimapButton()
    t.equal(button.name, "JustBetterCharacterPaneMinimapButton", "a name such addons look for")
    t.equal(game.env.JustBetterCharacterPaneMinimapButton, button, "reachable by that name")
    -- What such an addon does to a button it gathers.
    button.parent = game.env.UIParent
    button.SetPoint = function() end
    button:SetScript("OnDragStart", nil)
    button:SetScript("OnDragStop", nil)
    game.choose("Minimap button", false)
    t.equal(button:IsShown(), false, "the switch still hides it")
    game.choose("Minimap button", true)
    t.equal(button:IsShown(), true, "and shows it")
    game.click(button)
    t.equal(game.panel():IsShown(), false, "a click still closes the window")
    noErrors(game)
end)

t.test("the item level has the heavy outline, the enchant text the plain one", function()
    local game = gameWithPanel()
    t.equal(game.shown("CharacterHeadSlot").levelOutline, "THICKOUTLINE", "item level")
    t.equal(game.env.CharacterNeckSlot.children[1].fontStrings[2].font[3], "OUTLINE", "enchant")
    noErrors(game)
end)
