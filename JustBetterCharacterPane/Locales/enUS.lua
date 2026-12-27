local _, ns = ...

local L = setmetatable({}, {
    __index = function(_, key)
        return key
    end,
})
ns.L = L

L.CHAT_PREFIX = "|cff4fc3f7JustBetter|r Character Pane: "
-- The name of the page in the game's Settings window.
L.ADDON_NAME = "JustBetter Character Pane"

-- Shown next to a slot.
L.NO_ENCHANT = "No enchant"
-- Headers in the stats list.
L.ITEM_LEVEL = "Item level"
L.GEAR_SCORE = "Gear Score"
-- In front of the figures on the inspect window and in a player's tooltip.
L.SHORT_ITEM_LEVEL = "ilvl:"
L.SHORT_GEAR_SCORE = "GS:"
L.ENCHANTED = "Enchanted"

-- Slash commands.
L.HELP_HEADER = "commands"
L.HELP_LOG = "/jbcp log [n] - show the last n log lines (default 10)"
L.HELP_REFRESH = "/jbcp refresh - read every slot again"
L.HELP_COLOR = "/jbcp color level - colour item levels by how high they are for the character (default)\n"
    .. "  /jbcp color quality - colour item levels by the item's quality"
L.COLOR_BY_LEVEL = "item levels are coloured by how high they are for the character's level."
L.COLOR_BY_QUALITY = "item levels are coloured by the item's quality."
L.COLOR_USAGE = "use /jbcp color level or /jbcp color quality."
L.HELP_DUMP = "/jbcp dump - save what the game reports for every slot (for bug reports)"
L.LOG_EMPTY = "the log is empty."
L.REFRESHED = "read every slot again."
L.DUMP_SAVED = "saved %d slots of the %s. /reload writes it to disk."
L.DUMP_NOTHING = "nothing to save: open the character pane or inspect someone first."
L.HELP_OPTIONS = "/jbcp - open or close the control panel"
L.HELP_HELP = "/jbcp help - list the commands"
L.PANEL_FAILED = "the control panel could not be built on this client. /jbcp log shows why."

-- The control panel.
L.OPT_HEADER_LEVEL = "Item level"
L.OPT_ITEM_LEVEL = "Show item levels"
L.OPT_ITEM_LEVEL_TIP = "Shows each item's level inside its slot, on the character pane and the inspect window."
L.OPT_COLOR_QUALITY = "Colour by quality"
L.OPT_COLOR_QUALITY_TIP = "Off: an item level is coloured by how high it is for the character's level, from grey "
    .. "through white, green and blue to purple.\n\nOn: it has the colour of the item's quality."
L.OPT_AVERAGE = "Average"
L.OPT_AVERAGE_TIP = "Shows the average item level of the worn gear: as an Item Level section at the top of the "
    .. "character pane's stats, and beside the trinkets on the inspect window."
L.OPT_GEAR_SCORE = "Gear Score"
L.OPT_GEAR_SCORE_TIP = "Shows the gear score below the average item level, and in the tooltips of players and "
    .. "items. It adds up the level and quality of the worn items, weighted by slot.\n\nThe colour changes every 200 "
    .. "points: grey, white, green, blue, purple, orange, red."
L.OPT_TOOLTIP = "Player tooltips"
L.OPT_TOOLTIP_TIP = "Shows the average item level and gear score in a player's tooltip when you rest the mouse on "
    .. "them. The player has to be close enough to inspect."
L.OPT_ITEM_TOOLTIP = "Item tooltips"
L.OPT_ITEM_TOOLTIP_TIP = "Shows a piece of gear's gear score in its tooltip, and its item level if the tooltip does "
    .. "not already show one.\n\nIf the game or another addon already shows one of them, it is not added again."
L.OPT_BAGS = "Bag item levels"
L.OPT_BAGS_TIP = "Shows the item level on gear in the game's own bag windows, in the same corner and colour as on "
    .. "the gear slots.\n\nBag addons with their own windows are not affected. If another addon already writes item "
    .. "levels on the game's bag buttons, these are hidden until the next reload."
L.OPT_HEADER_ENCHANTS = "Enchants"
L.OPT_ENCHANT = "Show enchants"
L.OPT_ENCHANT_TIP = "Shows each item's enchant in short text beside its slot."
L.OPT_MISSING = "Mark missing enchants"
L.OPT_MISSING_TIP = 'Shows a red "No enchant" beside an item that could be enchanted and is not.'
L.OPT_BELOW_CAP = "Also below max level"
L.OPT_BELOW_CAP_TIP = "Off: missing enchants are marked only on a character at the level cap, since gear is "
    .. "replaced quickly before that.\n\nOn: they are marked at every level."
L.OPT_HEADER_GENERAL = "General"
L.OPT_TEXT_SIZE = "Text size"
L.OPT_TEXT_SIZE_TIP = "The size of the enchant text. The item level is one size larger."
L.OPT_MINIMAP = "Minimap button"
L.OPT_MINIMAP_TIP = "Shows the button on the minimap's edge that opens this window.\n\nWithout it, "
    .. "/jbcp opens the window, and so does the addon's page in the game's Options."
-- The Defaults button, where the game has no word of its own for it.
L.OPT_DEFAULTS = "Defaults"
L.OPT_DEFAULTS_TIP = "Puts every setting in this window back to what the addon starts with."

-- The minimap button's tooltip.
L.MINIMAP_CLICK = "Click to open or close the control panel."
L.MINIMAP_DRAG = "Drag to move this button."

-- The addon's page in the game's Options window, under AddOns.
L.PAGE_LABEL = "Settings"
L.PAGE_BUTTON = "Open the control panel"
L.PAGE_TIP = "The addon's settings are in a window of their own, so that you can watch the character pane "
    .. "while you change them. It stays open when you close this window.\n\nThe minimap button and "
    .. "/jbcp open it too."
L.PAGE_NOTE = "The settings are in the addon's own window: type /jbcp."

-- How English enchant text is shortened: { phrase, replacement }, matched as whole words without
-- regard to case. Order matters: a phrase must come before any shorter phrase it contains.
-- Other languages show the game's text unchanged until they get a list of their own.
ns.enchantWords = {
    enUS = {
        { "Spell Damage and Healing", "SP" },
        { "Damage and Healing Spells", "SP" },
        { "Healing and Spell Damage", "SP" },
        { "Spell Damage", "SP" },
        { "Spell Power", "SP" },
        { "Ranged Attack Power", "RAP" },
        { "Attack Power", "AP" },
        { "Healing Power", "Heal" },
        { "Healing Spells", "Heal" },
        { "Healing", "Heal" },
        { "Reinforced Armor", "Armor" },
        { "All Resistances", "All Res" },
        { "Resistance", "Res" },
        { "All Stats", "Stats" },
        { "Stamina", "Sta" },
        { "Strength", "Str" },
        { "Agility", "Agi" },
        { "Intellect", "Int" },
        { "Spirit", "Spi" },
        { "Defense Rating", "Def" },
        { "Defense", "Def" },
        { "Critical Strike", "Crit" },
        { "Weapon Damage", "Dmg" },
        { "Damage", "Dmg" },
        { "Mana Regeneration", "Mana Regen" },
        { "Minor Speed Increase", "Speed" },
        { "Movement Speed", "Speed" },
        { "Run Speed", "Speed" },
        { "Attack Speed", "Atk Speed" },
        { "Fiery Weapon", "Fiery" },
        { "Unholy Weapon", "Unholy" },
        { "Health", "HP" },
        -- Two effects in one enchant ("Spell Power +4 and Armor +24") become a list.
        { "and", "," },
    },
}
ns.enchantWords.enGB = ns.enchantWords.enUS
