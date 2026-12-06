-- Runs the whole addon against the stand-in game client (tests/fake_game.lua): load, open the
-- character pane, change gear, inspect someone. Catches errors in the flow between the files
-- that the per-file specs cannot see.
local t = ...

local newGame = dofile("tests/fake_game.lua")

local HEAD, NECK, CHEST, FINGER, MAIN_HAND, OFF_HAND, RANGED = 1, 2, 5, 11, 16, 17, 18

--- A level 60 character in mixed gear, with every kind of case the display has to handle.
local function dressedGame()
    local game = newGame()
    game.enchants[1900] = { text = "Enchanted: Crusader", marked = true }
    game.enchants[8218] = { text = "Enchanted: Spell Power +6", marked = true }
    game.enchants[929] = { text = "+7 Stamina", marked = false } -- a client that does not mark the line
    game.item(200, { level = 62, quality = 4 })
    game.item(871, { level = 47, classID = 2, subClassID = 0 })
    game.item(300, { level = 55, classID = 4, subClassID = 7 }) -- a libram
    game.wear("player", HEAD, 200)
    game.wear("player", NECK, 201, 8218)
    game.wear("player", FINGER, 202)
    game.wear("player", MAIN_HAND, 871, 1900)
    game.wear("player", OFF_HAND, 203, 929)
    game.wear("player", RANGED, 300)
    game.window("Character")
    return game
end

local function noErrors(game)
    local errors = game.logged("error")
    if #errors > 0 then
        error("the addon logged an error:\n" .. table.concat(errors, "\n"))
    end
end

t.test("the character pane shows item level and enchant next to each slot", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()

    local head = game.shown("CharacterHeadSlot")
    t.equal(head.level, "62", "head level")
    t.equal(head.enchant, "No enchant", "head enchant")
    t.equal(head.enchantColor[1] > head.enchantColor[2], true, "missing enchant is red")

    local neck = game.shown("CharacterNeckSlot")
    t.equal(neck.enchant, "+6 SP", "neck enchant")
    t.equal(neck.enchantColor[2] > neck.enchantColor[1], true, "enchant is green")

    local mainHand = game.shown("CharacterMainHandSlot")
    t.equal(mainHand.level, "47", "main hand level")
    t.equal(mainHand.enchant, "Crusader", "main hand enchant")

    t.equal(game.shown("CharacterSecondaryHandSlot").enchant, "+7 Sta", "off hand, found by comparing tooltips")

    local ring = game.shown("CharacterFinger0Slot")
    t.equal(ring.level, "60", "ring level")
    t.equal(ring.enchant, "", "a ring takes no enchant")

    local libram = game.shown("CharacterRangedSlot")
    t.equal(libram.level, "55", "libram level")
    t.equal(libram.enchant, "", "a libram takes no enchant")

    local empty = game.shown("CharacterChestSlot")
    t.equal(empty.level, "", "empty slot level")
    t.equal(empty.enchant, "", "empty slot enchant")
    noErrors(game)
end)

-- The stand-in's colour for quality q is { q / 10, 0.5, 0.5 }, so the red part tells where on the
-- ramp from poor (0.0) to epic (0.4) an item level landed.
local function redOf(game, buttonName)
    return math.floor(game.shown(buttonName).levelColor[1] * 1000 + 0.5) / 1000
end

t.test("the item level is coloured by how high it is for the character's level", function()
    local game = dressedGame()
    local ns = game.load()
    game.window("Character"):Show()
    t.equal(redOf(game, "CharacterHeadSlot"), 0.32, "level 62 at 60: a fifth of the way from rare to epic")
    t.equal(redOf(game, "CharacterFinger0Slot"), 0.3, "level 60 at 60: rare")
    t.equal(redOf(game, "CharacterMainHandSlot"), 0.04, "level 47 at 60: between poor and common")
    t.equal(redOf(game, "CharacterRangedSlot"), 0.2, "level 55 at 60: uncommon")

    local slash = game.env.SlashCmdList.JUSTBETTERCHARACTERPANE
    slash("color quality")
    t.equal(ns.db.settings.levelColor, "quality", "saved setting")
    t.equal(redOf(game, "CharacterHeadSlot"), 0.4, "the epic head by its quality")
    t.equal(redOf(game, "CharacterMainHandSlot"), 0.3, "the rare weapon by its quality")
    slash("color nonsense")
    t.equal(ns.db.settings.levelColor, "quality", "an unknown choice changes nothing")
    slash("color level")
    t.equal(redOf(game, "CharacterHeadSlot"), 0.32, "back to the level colours")
    noErrors(game)
end)

t.test("without the character's level the item level falls back to the quality colour", function()
    local game = dressedGame()
    game.levels.player = game.SECRET
    game.load()
    game.window("Character"):Show()
    t.equal(redOf(game, "CharacterMainHandSlot"), 0.3, "the rare weapon by its quality")
    noErrors(game)
end)

t.test("the character pane shows the average in an Item Level section of the stats list", function()
    local game = dressedGame()
    game.averages.player = 61.34
    game.load()
    game.window("Character"):Show()

    local section = game.section()
    t.equal(section.title, "Item Level", "the header carries the game's own wording")
    t.equal(section.value, "61.3", "value")
    t.equal(math.floor(section.color[1] * 1000 + 0.5) / 1000, 0.313, "1.34 above level 60: just past rare")
    t.equal(game.summary("Character"), nil, "no badge on the model when the stats list has the section")

    -- The list makes room: its top edge moves down by header and row (40 + 29), nothing else moves.
    local list = game.env.CharacterStatsPaneScrollBox.ScrollBox
    t.equal(list:GetNumPoints(), 2, "the list keeps its two anchors")
    local point, _, _, x, y = list:GetPoint(1)
    t.equal(point, "TOPLEFT", "first anchor")
    t.equal(x, 10, "left edge unchanged")
    t.equal(y, -77, "top edge 69 lower")
    point, _, _, x, y = list:GetPoint(2)
    t.equal(point, "BOTTOMRIGHT", "second anchor")
    t.equal(x, -30, "right edge unchanged")
    t.equal(y, 30, "bottom edge unchanged")

    game.averages.player = 62.06
    game.fire("PLAYER_AVG_ITEM_LEVEL_UPDATE")
    t.equal(game.section().value, "62.1", "after the game's update event")
    noErrors(game)
end)

t.test("without an average from the game the worn items are averaged, the ranged slot left out", function()
    local game = dressedGame()
    local ns = game.load()
    game.window("Character"):Show()
    -- Head 62, neck 60, ring 60, main hand 47, off hand 60; the libram (55) does not count.
    t.equal(game.section().value, "57.8", "five items")

    game.worn.player[MAIN_HAND] = nil
    game.env.PaperDollItemSlotButton_Update(game.env.CharacterMainHandSlot)
    t.equal(game.section().value, "60.5", "after unequipping the weapon")

    ns.db.settings.showAverage = false
    ns.RefreshAll()
    t.equal(game.section().value, "", "switched off while playing: no value")
    t.equal(game.section().listTop, -8, "and the list takes the section's room")
    game.wheel(game.env.CharacterStatsPaneScrollBox.ScrollBox, 1)
    t.equal(game.section().listTop, -8, "the wheel cannot bring an empty section back")

    ns.db.settings.showAverage = true
    ns.RefreshAll()
    t.equal(game.section().value, "60.5", "switched on again")
    t.equal(game.section().listTop, -77, "the section is back in view")
    noErrors(game)
end)

-- The owner tests on new characters too, and wants the section there at every level. (A rule
-- that hid it below level 10 was added unasked and taken out again the same day.)
t.test("a new character has the section too, with the game's number however small", function()
    local game = dressedGame()
    game.levels.player = 2
    game.averages.player = 0.3
    game.load()
    game.window("Character"):Show()
    t.equal(game.section().value, "0.3", "level 2: the game's average")
    t.equal(game.section().listTop, -77, "in its section")
    t.equal(game.section().catcher.wheelEnabled, true, "which slides like on any character")
    noErrors(game)
end)

t.test("the scroll bar spans the box from the section's top, not from the list's", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()
    local box = game.env.CharacterStatsPaneScrollBox
    local point, relativeTo, relativePoint, x, y = box.ScrollBar:GetPoint(1)
    t.equal(point, "TOPLEFT", "the bar's top anchor")
    t.equal(relativeTo, game.section().catcher, "hung from our fixed frame, not from the list")
    t.equal(relativePoint, "TOPRIGHT", "at the same corner")
    t.equal(x, 5, "same offset to the right")
    t.equal(y, -12, "same offset down")
    local _, bottomTo = box.ScrollBar:GetPoint(2)
    t.equal(bottomTo, box.ScrollBox, "the bar's bottom still follows the list")
    -- Our fixed frame starts where Blizzard put the list's top, wherever the list's top is now.
    local _, _, _, _, catcherTop = game.section().catcher:GetPoint(1)
    t.equal(catcherTop, -8, "the fixed frame's top")
    noErrors(game)
end)

t.test("with the average switched off at start-up the stats list is left alone", function()
    local game = dressedGame()
    game.env.JustBetterCharacterPaneDB = { settings = { showAverage = false } }
    game.load()
    game.window("Character"):Show()
    t.equal(game.section(), nil, "no section")
    local _, _, _, _, y = game.env.CharacterStatsPaneScrollBox.ScrollBox:GetPoint(1)
    t.equal(y, -8, "the list's top edge where Blizzard put it")
    noErrors(game)
end)

t.test("a client without that stats list gets the badge on the character pane", function()
    local game = newGame()
    game.noStatsList = true
    game.averages.player = 61.34
    game.wear("player", HEAD, 200)
    game.window("Character")
    game.load()
    game.window("Character"):Show()
    t.equal(game.summary("Character").text, "61.3", "badge")
    noErrors(game)
end)

t.test("the inspect window shows the average as a badge towards the model's lower right corner", function()
    local game = dressedGame()
    game.load()
    local host = game.window("Inspect")
    game.env.InspectFrame.unit = "target"
    game.levels.target = 44
    game.averages.target = 41.25
    game.loaded.Blizzard_InspectUI = true
    game.fire("ADDON_LOADED", "Blizzard_InspectUI")
    game.wear("target", HEAD, 200)
    host:Show()

    local badge = game.summary("Inspect")
    t.equal(badge.text, "41.3", "figure")
    t.equal(badge.label, "Item level", "label")
    t.equal(badge.labelColor[1], badge.labelColor[2], "the label is grey")
    -- Right-aligned 26 left of the slots, around the gap between the two trinkets.
    t.equal(badge.point[1], "BOTTOMRIGHT", "the figure's point")
    t.equal(badge.point[2], game.env.InspectTrinket1Slot, "hung from the second trinket")
    t.equal(badge.point[3], "TOPLEFT", "the slot's point")
    t.equal(badge.point[4], -26, "clear of the slots' own numbers")
    t.equal(badge.labelPoint[1], "TOPRIGHT", "the label's point")
    t.equal(badge.labelPoint[4], -26, "label under the figure")
    noErrors(game)
end)

-- The list's top edge is 8 below the box's when the section is out of view and 69 lower (77)
-- when it is fully in view.
t.test("the wheel slides the item level section out before the list scrolls, and back in", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()
    local list = game.env.CharacterStatsPaneScrollBox.ScrollBox
    local catcher = game.section().catcher
    t.equal(game.section().listTop, -77, "section in view")
    t.equal(catcher.wheelEnabled, true, "our frame takes the wheel while the section is in view")

    game.wheel(catcher, -1)
    t.equal(game.section().listTop, -31, "one notch down: 46 of the section slid out")
    game.wheel(catcher, 1)
    t.equal(game.section().listTop, -77, "one notch up: back in view")
    game.wheel(catcher, -1)
    game.wheel(catcher, -1)
    t.equal(game.section().listTop, -8, "two notches down: out of view")
    t.equal(catcher.wheelEnabled, false, "now the wheel belongs to Blizzard's list")

    -- The list is still at its own top, so a wheel up there can only mean our section.
    game.wheel(list, 1)
    t.equal(game.section().listTop, -54, "wheel up at the list's top slides the section back in")
    t.equal(catcher.wheelEnabled, true, "and our frame takes the wheel again")
    noErrors(game)
end)

t.test("the section stays out of view while the list is scrolled and returns at the top", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()
    local list = game.env.CharacterStatsPaneScrollBox.ScrollBox
    local catcher = game.section().catcher

    -- Dragging the scroll bar with the section in view.
    game.scrollList(0.3)
    t.equal(game.section().listTop, -8, "the list scrolled away: the section is out of view")
    t.equal(catcher.wheelEnabled, false, "the wheel scrolls Blizzard's list")
    game.wheel(list, 1)
    t.equal(game.section().listTop, -8, "a wheel up in mid-list is the list's own business")

    -- Back at the top without a wheel turning further: the section returns by itself.
    game.scrollList(0)
    t.equal(game.section().listTop, -8, "not at once")
    game.runTimers()
    t.equal(game.section().listTop, -77, "after a moment")
    t.equal(catcher.wheelEnabled, true, "our frame takes the wheel again")

    -- Back at the top with the wheel still turning: it slides in step by step instead.
    game.scrollList(0.3)
    game.scrollList(0)
    game.wheel(list, 1)
    t.equal(game.section().listTop, -54, "first notch beyond the top")
    game.runTimers()
    t.equal(game.section().listTop, -54, "the timer leaves a section that is already sliding alone")

    -- Scrolled away again before the moment has passed: it stays out.
    game.scrollList(0.3)
    game.scrollList(0)
    game.scrollList(0.2)
    game.runTimers()
    t.equal(game.section().listTop, -8, "still scrolled")
    noErrors(game)
end)

t.test("a slot follows Blizzard's own update when the item or its enchant changes", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()

    game.enchants[2545] = { text = "Enchanted: +1% Dodge", marked = true }
    game.wear("player", HEAD, 200, 2545)
    game.env.PaperDollItemSlotButton_Update(game.env.CharacterHeadSlot)
    t.equal(game.shown("CharacterHeadSlot").enchant, "+1% Dodge", "head after the arcanum")

    game.worn.player[HEAD] = nil
    game.env.PaperDollItemSlotButton_Update(game.env.CharacterHeadSlot)
    local head = game.shown("CharacterHeadSlot")
    t.equal(head.level, "", "head level after unequipping")
    t.equal(head.enchant, "", "head enchant after unequipping")
    noErrors(game)
end)

t.test("missing enchants are not marked below the level cap unless asked for", function()
    local game = dressedGame()
    game.levels.player = 59
    local ns = game.load()
    game.window("Character"):Show()
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "level 59")

    ns.db.settings.flagBelowMaxLevel = true
    ns.RefreshAll()
    t.equal(game.shown("CharacterHeadSlot").enchant, "No enchant", "level 59 with the setting on")
    noErrors(game)
end)

t.test("an item whose data arrives late is filled in by a retry", function()
    local game = dressedGame()
    game.item(204, { level = 63, cached = false })
    game.wear("player", CHEST, 204, 1900)
    game.load()
    game.window("Character"):Show()
    t.equal(game.shown("CharacterChestSlot").enchant, "Enchanted", "placeholder while the data is on its way")
    t.equal(game.requested[204], true, "the item's data was requested")

    game.items[204].cached = true
    game.runTimers()
    t.equal(game.shown("CharacterChestSlot").enchant, "Crusader", "after the retry")
    noErrors(game)
end)

t.test("the retries stop when the data never arrives", function()
    local game = dressedGame()
    game.item(204, { cached = false })
    game.wear("player", CHEST, 204)
    game.load()
    game.window("Character"):Show()
    local rounds = 0
    while game.runTimers() > 0 do
        rounds = rounds + 1
        assert(rounds < 50, "the addon keeps retrying")
    end
    noErrors(game)
end)

t.test("a hidden link or level shows nothing instead of raising an error", function()
    local game = dressedGame()
    game.worn.player[HEAD] = game.SECRET
    game.levels.player = game.SECRET
    game.load()
    game.window("Character"):Show()
    t.equal(game.shown("CharacterHeadSlot").level, "", "hidden link")
    t.equal(game.shown("CharacterFinger0Slot").enchant, "", "ring")
    local mainHand = game.shown("CharacterMainHandSlot")
    t.equal(mainHand.level, "47", "other slots still show")
    t.equal(mainHand.enchant, "Crusader", "other slots still show their enchant")
    noErrors(game)
end)

t.test("the inspect window is set up when Blizzard loads it and filled on INSPECT_READY", function()
    local game = dressedGame()
    game.load()

    local host = game.window("Inspect")
    game.env.InspectFrame.unit = "target"
    game.levels.target = 60
    game.loaded.Blizzard_InspectUI = true
    game.fire("ADDON_LOADED", "Blizzard_InspectUI")
    host:Show()
    t.equal(game.shown("InspectHeadSlot").level, "", "before the inspected player's items arrive")

    game.wear("target", HEAD, 200, 1900)
    game.wear("target", MAIN_HAND, 871)
    game.fire("INSPECT_READY", "Player-1-0001")
    local head = game.shown("InspectHeadSlot")
    t.equal(head.level, "62", "inspected head level")
    t.equal(head.enchant, "Crusader", "inspected head enchant")
    t.equal(game.shown("InspectMainHandSlot").enchant, "No enchant", "inspected weapon without enchant")
    noErrors(game)
end)

t.test("the item level sits inside the slot's box and the enchant beside it", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()

    -- A slot of the left column: level in the box's top left corner, enchant to the right.
    local head = game.shown("CharacterHeadSlot")
    t.equal(head.levelPoint[1], "TOPLEFT", "the level's corner")
    t.equal(head.levelPoint[2], game.env.CharacterHeadSlot, "of the slot itself")
    t.equal(head.levelPoint[3], "TOPLEFT", "the slot's corner")
    t.equal(head.levelPoint[4], 2, "a little in")
    t.equal(head.levelPoint[5], -2, "a little down")
    t.equal(head.enchantPoint[1], "LEFT", "the enchant starts")
    t.equal(head.enchantPoint[3], "RIGHT", "at the slot's right edge")
    t.equal(head.enchantPoint[4], 8, "clear of the border")
    t.equal(head.enchantPoint[5], 0, "centred on the slot")

    -- A slot of the right column runs the other way; the level is in the same corner.
    game.enchants[927] = { text = "Enchanted: +7 Strength", marked = true }
    game.wear("player", 10, 205, 927)
    game.env.PaperDollItemSlotButton_Update(game.env.CharacterHandsSlot)
    local hands = game.shown("CharacterHandsSlot")
    t.equal(hands.levelPoint[1], "TOPLEFT", "the level's corner, right column")
    t.equal(hands.enchantPoint[1], "RIGHT", "the enchant ends")
    t.equal(hands.enchantPoint[3], "LEFT", "at the slot's left edge")
    t.equal(hands.enchantPoint[4], -8, "clear of the border")

    -- The middle weapon has neighbours on both sides: its enchant goes above.
    local offHand = game.shown("CharacterSecondaryHandSlot")
    t.equal(offHand.levelPoint[1], "TOPLEFT", "the level's corner, weapon")
    t.equal(offHand.enchantPoint[1], "BOTTOM", "the enchant's bottom")
    t.equal(offHand.enchantPoint[3], "TOP", "on the slot's top")
    noErrors(game)
end)

t.test("the inspect window's outer weapons have their enchant beside them too", function()
    local game = dressedGame()
    game.load()
    local host = game.window("Inspect")
    game.env.InspectFrame.unit = "target"
    game.levels.target = 60
    game.loaded.Blizzard_InspectUI = true
    game.fire("ADDON_LOADED", "Blizzard_InspectUI")
    game.wear("target", MAIN_HAND, 871, 1900)
    game.wear("target", RANGED, 300)
    host:Show()

    local mainHand = game.shown("InspectMainHandSlot")
    t.equal(mainHand.level, "47", "level")
    t.equal(mainHand.levelPoint[1], "TOPLEFT", "in the box")
    t.equal(mainHand.enchant, "Crusader", "enchant")
    t.equal(mainHand.enchantPoint[1], "RIGHT", "to the left of the slot")
    t.equal(mainHand.enchantPoint[3], "LEFT", "from its left edge")
    local ranged = game.shown("InspectRangedSlot")
    t.equal(ranged.level, "55", "the libram's level, in its box")
    t.equal(ranged.enchant, "", "and nothing beside it")
    noErrors(game)
end)

t.test("an outer weapon's text ends short of another addon's button that is in its way", function()
    local game = dressedGame()
    game.enchants[664] = { text = "Enchanted: Scope (+7 Damage)", marked = true }
    game.item(400, { level = 63, classID = 2, subClassID = 2 }) -- a bow
    game.load()
    local host = game.window("Inspect")
    game.env.InspectFrame.unit = "target"
    game.levels.target = 60
    game.loaded.Blizzard_InspectUI = true
    game.fire("ADDON_LOADED", "Blizzard_InspectUI")
    game.wear("target", MAIN_HAND, 871, 1900)
    game.wear("target", RANGED, 400, 664)
    host:Show()

    local ranged = game.shown("InspectRangedSlot")
    t.equal(ranged.enchant, "+7 Dmg", "the scope, shortened")
    t.equal(ranged.enchantWidth, 92, "nothing in the way: the full width")

    -- Pawn's button, 50 to the right of where the text starts (every widget of the stand-in
    -- starts at 100) and level with it.
    local pawn = game.env.CreateFrame("Button", "PawnUI_InspectPawnButton", host)
    pawn.left, pawn.right = 150, 190
    game.fire("INSPECT_READY", "Player-1-0001")
    t.equal(game.shown("InspectRangedSlot").enchantWidth, 47, "ends 3 short of the button")
    t.equal(game.shown("InspectMainHandSlot").enchantWidth, 92, "the main hand runs the other way: untouched")

    -- The same button below the text is not in its way.
    pawn.top, pawn.bottom = 400, 380
    game.fire("INSPECT_READY", "Player-1-0001")
    t.equal(game.shown("InspectRangedSlot").enchantWidth, 92, "full width again")
    noErrors(game)
end)

t.test("a language without a word list shows the game's text unchanged", function()
    local game = dressedGame()
    game.locale = "deDE"
    game.enchants[929] = { text = "+7 Ausdauer", marked = true }
    game.load()
    game.window("Character"):Show()
    t.equal(game.shown("CharacterSecondaryHandSlot").enchant, "+7 Ausdauer")
    noErrors(game)
end)

t.test("the slash commands run, and the dump records every slot of an open window", function()
    local game = dressedGame()
    local ns = game.load()
    local slash = game.env.SlashCmdList.JUSTBETTERCHARACTERPANE
    game.window("Character"):Show()
    slash("")
    slash("log 5")
    slash("refresh")
    slash("dump")
    local dump = ns.db.debug["character pane"]
    t.equal(dump.slots.MainHand.enchantId, 1900, "dumped enchant id")
    t.equal(dump.slots.MainHand.tooltip[3], "15|Enchanted: Crusader", "dumped tooltip line")
    t.equal(dump.slots.Head.enchantShown, "No enchant", "dumped text")
    -- A development build also dumps by itself shortly after a window first opens.
    ns.db.debug = nil
    game.runTimers()
    t.equal(ns.db.debug["character pane"] ~= nil, true, "automatic dump")
    noErrors(game)
end)

t.test("a release build logs no per-slot lines and does not dump by itself", function()
    local game = dressedGame()
    game.version = "0.1.0"
    local ns = game.load()
    game.window("Character"):Show()
    game.runTimers()
    t.equal(ns.db.debug, nil, "no automatic dump")
    for _, line in ipairs(game.logged("info")) do
        if line:find("|pane|character pane Head", 1, true) then
            error("per-slot log line in a release build: " .. line)
        end
    end
    noErrors(game)
end)

-- The settings page ----------------------------------------------------------------------------

t.test("the settings page lists every setting, in the addon list of the game's Settings window", function()
    local game = dressedGame()
    game.load()
    local page = game.page()
    t.equal(page.name, "JustBetter Character Pane", "the page's name")
    t.equal(page.inAddOnList, true, "listed under AddOns")
    t.equal(
        table.concat(game.pageRows(), "\n"),
        table.concat({
            "[Gear slots]",
            "[x] Item level",
            "[ ] Colour item levels by quality",
            "[x] Enchant",
            "Text size: 10",
            "[Average item level]",
            "[x] Average item level",
            "[Missing enchants]",
            "[x] Mark missing enchants",
            "[ ] Below the level cap too",
            "[Slots that should have an enchant]",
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
        }, "\n"),
        "the page"
    )
    for _, row in ipairs(page.rows) do
        if row.setting and (row.tooltip == nil or row.tooltip == "") then
            error("the control " .. row.name .. " has no tooltip")
        end
    end
    t.equal(game.delegatedCalls, 0, "a client without CreateSecureDelegate makes the rows directly")
    noErrors(game)
end)

t.test("where the client has CreateSecureDelegate the rows are made through it", function()
    local game = dressedGame()
    game.withSecureDelegate()
    game.load()
    t.equal(#game.page().rows, 23, "all rows")
    -- 4 headers, 18 checkboxes, the slider with its options and their label.
    t.equal(game.delegatedCalls, 4 + 18 + 3, "calls through the delegate")
    noErrors(game)
end)

t.test("a secure delegate that hands nothing back is given up on, and the page is whole", function()
    local game = dressedGame()
    game.withSecureDelegate(true)
    game.load()
    t.equal(#game.page().rows, 23, "all rows")
    t.equal(game.delegatedCalls, 1, "tried once")
    t.equal(#game.logged("warn"), 1, "one warning")
    t.equal(game.pageRows()[5], "Text size: 10", "the slider is there")
    noErrors(game)
end)

t.test("the page uses the game's own slot names and ours where the game has none", function()
    local game = dressedGame()
    game.env.INVTYPE_HEAD = "Kopf"
    game.env.INVTYPE_NECK = nil
    game.load()
    local rows = game.pageRows()
    t.equal(rows[12], "[x] Kopf", "the game's word")
    t.equal(rows[13], "[x] Neck", "our word")
    noErrors(game)
end)

t.test("a client without the Settings functions gets no page, and a warning in the log", function()
    local game = dressedGame()
    game.env.Settings = nil
    game.load()
    game.window("Character"):Show()
    t.equal(game.page(), nil, "no page")
    t.equal(game.shown("CharacterHeadSlot").level, "62", "the display works without it")
    t.equal(#game.logged("warn"), 1, "one warning")
    game.env.SlashCmdList.JUSTBETTERCHARACTERPANE("options")
    noErrors(game)
end)

t.test("the switches for item level, enchant and missing enchants show at once", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()
    t.equal(game.shown("CharacterHeadSlot").level, "62", "item level, before")

    game.choose("Item level", false)
    t.equal(game.shown("CharacterHeadSlot").level, "", "item level off")
    t.equal(game.shown("CharacterNeckSlot").enchant, "+6 SP", "the enchant stays")
    game.choose("Item level", true)
    t.equal(game.shown("CharacterHeadSlot").level, "62", "item level on again")

    -- The enchant text and the marker for a missing one have a switch each.
    game.choose("Enchant", false)
    t.equal(game.shown("CharacterNeckSlot").enchant, "", "enchant off")
    t.equal(game.shown("CharacterHeadSlot").enchant, "No enchant", "the marker stays")
    game.choose("Mark missing enchants", false)
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "marker off")
    game.choose("Enchant", true)
    t.equal(game.shown("CharacterNeckSlot").enchant, "+6 SP", "enchant on again")
    t.equal(game.shown("CharacterHeadSlot").enchant, "", "and still no marker")
    noErrors(game)
end)

t.test("the level cap switch and the slot switches decide where a missing enchant is marked", function()
    local game = dressedGame()
    game.levels.player = 59
    local ns = game.load()
    game.window("Character"):Show()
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

t.test("the colour switch and /jbcp color are one setting", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()
    -- The head is level 62 on a level 60 character: between blue (0.3) and purple (0.4) by level.
    t.equal(redOf(game, "CharacterHeadSlot"), 0.32, "by level")
    local setting = game.choose("Colour item levels by quality", true)
    t.equal(redOf(game, "CharacterHeadSlot"), 0.4, "by quality: an epic")
    game.env.SlashCmdList.JUSTBETTERCHARACTERPANE("color level")
    t.equal(redOf(game, "CharacterHeadSlot"), 0.32, "by level again")
    t.equal(setting:GetValue(), false, "the page shows what the command set")
    noErrors(game)
end)

t.test("the text size slider resizes the slots' text and the inspect window's badge", function()
    local game = dressedGame()
    local ns = game.load()
    local host = game.window("Inspect")
    game.env.InspectFrame.unit = "target"
    game.levels.target = 60
    game.averages.target = 55
    game.loaded.Blizzard_InspectUI = true
    game.fire("ADDON_LOADED", "Blizzard_InspectUI")
    game.wear("target", HEAD, 200)
    host:Show()
    game.window("Character"):Show()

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
    -- The window hands over whatever the slider is at; only whole sizes on offer are kept.
    game.choose("Text size", 99.4)
    t.equal(ns.db.settings.fontSize, 14, "kept within what is on offer")
    noErrors(game)
end)

t.test("the average's switch takes the section away and brings it back", function()
    local game = dressedGame()
    game.averages.player = 58.5
    game.load()
    game.window("Character"):Show()
    t.equal(game.section().value, "58.5", "the section, before")
    t.equal(game.section().listTop, -77, "the list starts below the section")

    game.choose("Average item level", false)
    t.equal(game.section().value, "", "no number")
    t.equal(game.section().listTop, -8, "the list has its room back")
    game.choose("Average item level", true)
    t.equal(game.section().value, "58.5", "the number again")
    t.equal(game.section().listTop, -77, "and the section's room")
    noErrors(game)
end)

t.test("an average switched off at start-up gets its section when it is switched on", function()
    local game = dressedGame()
    game.averages.player = 58.5
    game.env.JustBetterCharacterPaneDB = { settings = { showAverage = false } }
    game.load()
    game.window("Character"):Show()
    t.equal(game.section(), nil, "no section at first")
    game.choose("Average item level", true)
    t.equal(game.section().value, "58.5", "built and filled")
    noErrors(game)
end)

t.test("a setting that does not change is neither logged nor applied again", function()
    local game = dressedGame()
    game.load()
    game.window("Character"):Show()
    local function optionLines()
        local count = 0
        for _, line in ipairs(game.logged("info")) do
            if line:find("|options|JBCP_", 1, true) then
                count = count + 1
            end
        end
        return count
    end
    game.choose("Text size", 10)
    game.choose("Item level", true)
    t.equal(optionLines(), 0, "nothing changed")
    game.choose("Text size", 12)
    t.equal(optionLines(), 1, "one change")
    noErrors(game)
end)

t.test("the Defaults button of the Settings window puts every setting back", function()
    local game = dressedGame()
    local ns = game.load()
    game.window("Character"):Show()
    game.choose("Item level", false)
    game.choose("Colour item levels by quality", true)
    game.choose("Text size", 14)
    game.choose("Shoulder", true)
    game.choose("Head", false)
    for _, row in ipairs(game.page().rows) do
        if row.setting then
            row.setting:SetValueToDefault()
        end
    end
    local settings = ns.db.settings
    t.equal(settings.showItemLevel, true, "item level")
    t.equal(settings.levelColor, "level", "colour")
    t.equal(settings.fontSize, 10, "text size")
    t.equal(next(settings.slots), nil, "no slot choice left")
    noErrors(game)
end)
