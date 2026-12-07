local t = ...

local function load()
    return t.loadAddonFile("ItemLink.lua", {}).ItemLink
end

-- Item strings in the shape the Forever client produces (id, enchant, four gems, suffix, unique
-- id, level, specialization, then bonus ids).
local PLAIN = "item:271668::::::::60:1484::75:::::::"
local ENCHANTED = "item:871:1900:::::::60:1484::75:::::::"

t.test("parse reads item id and enchant id from an item string", function()
    local ItemLink = load()
    local itemId, enchantId, itemString = ItemLink.parse(ENCHANTED)
    t.equal(itemId, 871, "item id")
    t.equal(enchantId, 1900, "enchant id")
    t.equal(itemString, ENCHANTED, "item string")
end)

t.test("parse reports no enchant for an empty or zero enchant field", function()
    local ItemLink = load()
    local itemId, enchantId = ItemLink.parse(PLAIN)
    t.equal(itemId, 271668, "item id")
    t.equal(enchantId, nil, "enchant id")
    local _, zero = ItemLink.parse("item:871:0:::::::60")
    t.equal(zero, nil, "zero enchant id")
end)

t.test("parse finds the item string inside a coloured chat link", function()
    local ItemLink = load()
    local link = "|cnIQ3:|Hitem:871:1900:::::::60:1484::75:::::::|h[Flurry Axe]|h|r"
    local itemId, enchantId, itemString = ItemLink.parse(link)
    t.equal(itemId, 871, "item id")
    t.equal(enchantId, 1900, "enchant id")
    t.equal(itemString, ENCHANTED, "item string")
end)

t.test("parse returns nil for anything that is not an item link", function()
    local ItemLink = load()
    t.equal(ItemLink.parse(nil), nil, "nil")
    t.equal(ItemLink.parse(42), nil, "number")
    t.equal(ItemLink.parse("|Hspell:1234|h[Spell]|h"), nil, "spell link")
    t.equal(ItemLink.parse("item:"), nil, "item string without an id")
end)

t.test("withoutEnchant removes only the enchant field", function()
    local ItemLink = load()
    t.equal(ItemLink.withoutEnchant(ENCHANTED), "item:871::::::::60:1484::75:::::::")
    t.equal(ItemLink.withoutEnchant(PLAIN), PLAIN, "item without enchant")
end)
