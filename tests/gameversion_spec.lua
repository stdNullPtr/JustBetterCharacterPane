local t = ...

-- Figures the game cannot be asked for are kept in the addon and can go stale with a new game version. After going
-- through the list below, put the new interface number here.
local CHECKED_FOR = "16001"

local TO_CHECK = [[
  GearScore.lua   STEP, the points per colour: 200 fits the item levels of a level 60 game
  GearScore.lua   QUALITY, the formula: its figures are for item levels below 100
  LevelColor.lua  LEADS, how far an item level is above or below the character's level for each colour
  Rules.lua       defaults, the slots that take an enchant]]

t.test("the figures kept by hand were checked for the TOC's game version", function()
    local toc = t.readFile("JustBetterCharacterPane/JustBetterCharacterPane.toc")
    local interface = toc:match("## Interface:%s*([^\r\n]-)%s*[\r\n]")
    if interface ~= CHECKED_FOR then
        error(
            ("the TOC says interface %s, these were last checked for %s:\n%s\nThen set CHECKED_FOR in %s."):format(
                tostring(interface),
                CHECKED_FOR,
                TO_CHECK,
                "tests/gameversion_spec.lua"
            ),
            0
        )
    end
end)
