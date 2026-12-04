-- English text. Every string the player sees lives in a locale table, never in code.
-- A missing key falls back to the key itself, and tests/toc_locale_spec.lua fails the build for it.
local _, ns = ...

local L = setmetatable({}, {
    __index = function(_, key)
        return key
    end,
})
ns.L = L

L.CHAT_PREFIX = "|cff4fc3f7JustBetter|r Character Pane: "

-- Shown next to a slot.
L.NO_ENCHANT = "No enchant"
-- Shown after the window's "Level 60 Paladin" line: a grey label, then the average in its colour.
L.AVERAGE_ITEM_LEVEL = "|cffb0b0b0Item level|r %.1f"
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
