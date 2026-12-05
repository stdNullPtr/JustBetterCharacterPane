local t = ...

local function load()
    local ns = t.loadAddonFile("Locales/enUS.lua", {})
    t.loadAddonFile("EnchantText.lua", ns)
    return ns.EnchantText, ns.EnchantText.compile(ns.enchantWords.enUS)
end

t.test("shorten abbreviates stats and keeps names", function()
    local EnchantText, words = load()
    local cases = {
        { "+7 Stamina", "+7 Sta" },
        { "+10 Stamina", "+10 Sta" },
        { "+15 Agility", "+15 Agi" },
        { "+9 Strength", "+9 Str" },
        { "+22 Intellect", "+22 Int" },
        { "+9 Spirit", "+9 Spi" },
        { "+4 All Stats", "+4 Stats" },
        { "+5 All Resistances", "+5 All Res" },
        { "+15 Fire Resistance", "+15 Fire Res" },
        { "+3 Defense", "+3 Def" },
        { "+30 Spell Power", "+30 SP" },
        { "+8 Spell Damage and Healing", "+8 SP" },
        { "+20 Holy Spell Damage", "+20 Holy SP" },
        { "+55 Healing Spells", "+55 Heal" },
        { "+26 Attack Power", "+26 AP" },
        { "+24 Ranged Attack Power", "+24 RAP" },
        { "+5 Weapon Damage", "+5 Dmg" },
        { "+100 Health", "+100 HP" },
        { "+70 Armor", "+70 Armor" },
        { "+1% Dodge", "+1% Dodge" },
        { "+1% Critical Strike", "+1% Crit" },
        { "Crusader", "Crusader" },
        { "Lifestealing", "Lifestealing" },
        { "Fiery Weapon", "Fiery" },
        { "Minor Speed Increase", "Speed" },
    }
    for _, case in ipairs(cases) do
        t.equal(EnchantText.shorten(case[1], words), case[2], case[1])
    end
end)

t.test("shorten moves a trailing amount to the front", function()
    local EnchantText, words = load()
    t.equal(EnchantText.shorten("Reinforced Armor +40", words), "+40 Armor")
    t.equal(EnchantText.shorten("Spell Power +6", words), "+6 SP")
    t.equal(EnchantText.shorten("Dodge +1%", words), "+1% Dodge")
end)

-- The enchant lines of the owner's and an inspected player's gear, as logged in game on
-- 2026-12-04 (after the "Enchanted: " wrapper is removed).
t.test("shorten handles the wording Forever uses", function()
    local EnchantText, words = load()
    local cases = {
        { "Defense +5", "+5 Def" },
        { "+5 Agility", "+5 Agi" },
        { "Stamina +8", "+8 Sta" },
        { "Crusader", "Crusader" },
        { "Minor Speed Increase", "Speed" },
        { "Thorium Spike (20-30)", "Thorium Spike (20-30)" },
        { "Spell Power +4 and Armor +24", "+4 SP, +24 Armor" },
    }
    for _, case in ipairs(cases) do
        t.equal(EnchantText.shorten(case[1], words), case[2], case[1])
    end
end)

t.test("shorten keeps only the amount of a name followed by an amount in brackets", function()
    local EnchantText, words = load()
    t.equal(EnchantText.shorten("Scope (+7 Damage)", words), "+7 Dmg", "scope, as seen on an inspected hunter")
    t.equal(EnchantText.shorten("Scope (+3% Hit)", words), "+3% Hit")
    t.equal(EnchantText.shorten("Reinforced (+40 Armor)", words), "+40 Armor")
    t.equal(EnchantText.shorten("Thorium Spike (20-30)", words), "Thorium Spike (20-30)", "a range is not an amount")
    t.equal(EnchantText.shorten("Crusader", words), "Crusader", "no brackets")
end)

t.test("shorten lists the effects of an enchant that has two", function()
    local EnchantText, words = load()
    t.equal(EnchantText.shorten("Attack Power +10 and Armor +24", words), "+10 AP, +24 Armor")
    t.equal(EnchantText.shorten("+10 Stamina and +4 Defense", words), "+10 Sta, +4 Def")
    t.equal(EnchantText.shorten("+8 Spell Damage and Healing", words), "+8 SP", "one effect with 'and' in its name")
end)

t.test("shorten matches whole words only and ignores case", function()
    local EnchantText, words = load()
    t.equal(EnchantText.shorten("+5 Spirited Defense", words), "+5 Spirited Def")
    t.equal(EnchantText.shorten("+7 stamina", words), "+7 Sta")
end)

t.test("shorten without a word list only tidies the text", function()
    local EnchantText = load()
    t.equal(EnchantText.shorten("+7  Ausdauer", nil), "+7 Ausdauer")
    t.equal(EnchantText.shorten("Ausdauer +7", nil), "+7 Ausdauer")
end)

t.test("unwrap removes the game's wrapper in any word order", function()
    local EnchantText = load()
    t.equal(EnchantText.unwrap("Enchanted: +7 Stamina", "Enchanted: %s"), "+7 Stamina")
    t.equal(EnchantText.unwrap("+7 Ausdauer (verzaubert)", "%s (verzaubert)"), "+7 Ausdauer")
    t.equal(EnchantText.unwrap("+7 Stamina", "Enchanted: %s"), "+7 Stamina", "no wrapper in text")
    t.equal(EnchantText.unwrap("Enchanted: +7 Stamina", nil), "Enchanted: +7 Stamina", "no wrapper known")
end)

t.test("plain strips colour codes and textures", function()
    local EnchantText = load()
    t.equal(EnchantText.plain("|cff00ff00+7 Stamina|r"), "+7 Stamina")
    t.equal(EnchantText.plain("|cnGREEN_FONT_COLOR:Crusader|r "), "Crusader")
    t.equal(EnchantText.plain("Crusader |A:Professions-Icon-Quality-Tier3-Small:20:20|a"), "Crusader")
end)

t.test("pick prefers the line the client marked as the enchant", function()
    local EnchantText = load()
    local lines = {
        { text = "Flurry Axe", type = 22 },
        { text = "+7 Stamina", type = 0 },
        { text = "Enchanted: Crusader", type = 15 },
    }
    local text, how = EnchantText.pick(lines, 15)
    t.equal(text, "Enchanted: Crusader")
    t.equal(how, "type")
end)

t.test("pick falls back to the first line the bare item does not have", function()
    local EnchantText = load()
    local lines = {
        { text = "Wall of the Dead" },
        { text = "+11 Stamina" },
        { text = "+7 Stamina" },
        { text = "Durability 120 / 120" },
    }
    local bare = {
        { text = "Wall of the Dead" },
        { text = "+11 Stamina" },
        { text = "Durability 120 / 120" },
    }
    local text, how = EnchantText.pick(lines, 15, bare)
    t.equal(text, "+7 Stamina")
    t.equal(how, "diff")
end)

t.test("pick tells an enchant apart from an identical stat line of the item", function()
    local EnchantText = load()
    local lines = { { text = "Shield" }, { text = "+7 Stamina" }, { text = "+7 Stamina" } }
    local bare = { { text = "Shield" }, { text = "+7 Stamina" } }
    local text = EnchantText.pick(lines, nil, bare)
    t.equal(text, "+7 Stamina")
end)

t.test("pick reports none when nothing marks or distinguishes an enchant", function()
    local EnchantText = load()
    local lines = { { text = "Shield" } }
    local text, how = EnchantText.pick(lines, 15, lines)
    t.equal(text, nil)
    t.equal(how, "none")
end)
