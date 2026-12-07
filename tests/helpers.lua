-- What the specs that run the whole addon share: a dressed character and a few checks.
--
--   local helpers = dofile("tests/helpers.lua")
local helpers = {}

helpers.newGame = dofile("tests/fake_game.lua")

local HEAD, NECK, FINGER, MAIN_HAND, OFF_HAND, RANGED = 1, 2, 11, 16, 17, 18

--- A level 60 character in mixed gear, with every kind of case the display has to handle. The
--- character pane exists and is closed.
function helpers.dressedGame()
    local game = helpers.newGame()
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

--- Fails when the addon logged an error.
function helpers.noErrors(game)
    local errors = game.logged("error")
    if #errors > 0 then
        error("the addon logged an error:\n" .. table.concat(errors, "\n"), 2)
    end
end

--- The red part of the colour of a slot's item level. The stand-in's colour for quality q is
--- { q / 10, 0.5, 0.5 }, so it tells where on the ramp from poor (0.0) to epic (0.4) the item
--- level landed.
function helpers.redOf(game, buttonName)
    return math.floor(game.shown(buttonName).levelColor[1] * 1000 + 0.5) / 1000
end

return helpers
