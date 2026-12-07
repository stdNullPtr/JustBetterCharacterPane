-- Reads one equipped item from the game: item level, quality, enchant and the enchant's text.
local _, ns = ...

local ItemLink, EnchantText = ns.ItemLink, ns.EnchantText

local Gear = {}
ns.Gear = Gear

-- Looking up an enchant's text needs the item's data; give up after this many empty answers.
local MAX_LOOKUPS = 5

-- Enchant id -> { raw = the tooltip line, short = the text to show, how = how the line was found }.
-- An enchant's text does not change during a session, so each id is looked up once.
local known = {}
local failedLookups = {}

local enchantLineType -- Enum.TooltipDataLineType.ItemEnchantmentPermanent, when the client has it
local wrapper -- the game's "Enchanted: %s" format string, when the client has it
local words -- compiled word list for the client's language, when there is one
local scoped = {} -- weapon subclass id -> true for weapons that take a scope

--- nil for a Hidden value (Forever hides some values from addons, mostly in combat), else the value.
local function visible(value)
    if issecretvalue(value) then
        return nil
    end
    return value
end

--- The lines of an item's tooltip as { text = string, type = number? }, or nil without a tooltip.
--- @param hyperlink string An item link or item string
function Gear.tooltipLines(hyperlink)
    local data = C_TooltipInfo.GetHyperlink(hyperlink)
    local source = data and visible(data.lines)
    if type(source) ~= "table" then
        return nil
    end
    local lines = {}
    for i = 1, #source do
        local line = source[i]
        local text = visible(line.leftText)
        if type(text) == "string" and text ~= "" then
            lines[#lines + 1] = { text = text, type = visible(line.type) }
        end
    end
    return lines
end

local function lookUpEnchant(itemString, enchantId)
    local lines = Gear.tooltipLines(itemString)
    local raw, how
    if lines then
        raw, how = EnchantText.pick(lines, enchantLineType)
        if not raw then
            -- The client did not mark the line: compare with the same item without its enchant.
            local bareLines = Gear.tooltipLines(ItemLink.withoutEnchant(itemString))
            if bareLines then
                raw, how = EnchantText.pick(lines, nil, bareLines)
            end
        end
    end
    if not raw then
        local failures = (failedLookups[enchantId] or 0) + 1
        failedLookups[enchantId] = failures
        if failures == MAX_LOOKUPS then
            ns.log:warn("gear", "enchant %d: no enchant line in the tooltip of %s", enchantId, itemString)
        end
        return nil
    end
    local short = EnchantText.shorten(EnchantText.unwrap(EnchantText.plain(raw), wrapper), words)
    local entry = { raw = raw, short = short, how = how }
    known[enchantId] = entry
    ns.log:info("gear", 'enchant %d: "%s" shown as "%s" (found by %s)', enchantId, raw, short, how)
    return entry
end

--- The link of the item `unit` wears in `slotId`, or nil for an empty slot.
function Gear.link(unit, slotId)
    return visible(GetInventoryItemLink(unit, slotId))
end

--- Fills `out` with what the display needs for the item `unit` wears in `slotId`:
--- link, itemId, enchantId, itemLevel, quality, takesScope, isFishingPole, enchantShort,
--- enchantRaw, and pending (true while the game has not delivered all the item's data yet).
--- @return boolean hasItem false for an empty slot
function Gear.read(unit, slotId, out)
    local link = Gear.link(unit, slotId)
    local itemId, enchantId, itemString = ItemLink.parse(link)
    if not itemId or not itemString then
        return false
    end
    out.link, out.itemId, out.enchantId = link, itemId, enchantId

    local cached = C_Item.IsItemDataCachedByID(itemId)
    if not cached then
        C_Item.RequestLoadItemDataByID(itemId)
    end
    out.pending = not cached
    -- The item string holds every field of the link (bonus ids, level), so it names the same item.
    out.itemLevel = visible(C_Item.GetDetailedItemLevelInfo(itemString))
    out.quality = visible(GetInventoryItemQuality(unit, slotId))

    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemId)
    local isWeapon = classID == Enum.ItemClass.Weapon
    out.takesScope = isWeapon and scoped[subClassID] == true
    out.isFishingPole = isWeapon and subClassID == Enum.ItemWeaponSubclass.Fishingpole

    out.enchantShort, out.enchantRaw = nil, nil
    if enchantId then
        local entry = known[enchantId]
        if not entry and cached then
            entry = lookUpEnchant(itemString, enchantId)
        end
        if entry then
            out.enchantShort, out.enchantRaw = entry.short, entry.raw
        elseif (failedLookups[enchantId] or 0) < MAX_LOOKUPS then
            out.pending = true
        end
    end
    return true
end

--- The average item level of what `unit` wears as the game itself computes it, or nil when the
--- game has none to give. `unit` is "player" or the unit being inspected.
function Gear.averageLevel(unit)
    local level
    if unit == "player" then
        local _, equipped = GetAverageItemLevel()
        level = visible(equipped)
    else
        level = visible(C_PaperDollInfo.GetInspectItemLevel(unit))
    end
    if type(level) == "number" and level > 0 then
        return level
    end
    return nil
end

--- The level of `unit`, or nil when the game hides it.
function Gear.unitLevel(unit)
    return visible(UnitLevel(unit))
end

ns.modules[#ns.modules + 1] = function()
    local lineTypes = Enum.TooltipDataLineType
    enchantLineType = lineTypes and lineTypes.ItemEnchantmentPermanent
    local format = ns.Global("ENCHANTED_TOOLTIP_LINE")
    wrapper = type(format) == "string" and format or nil
    local wordList = ns.enchantWords[GetLocale()]
    words = wordList and EnchantText.compile(wordList)

    local subclass = Enum.ItemWeaponSubclass
    scoped[subclass.Bows] = true
    scoped[subclass.Guns] = true
    scoped[subclass.Crossbow] = true

    ns.log:info(
        "gear",
        "enchant line type %s, wrapper %s, word list %s",
        tostring(enchantLineType),
        wrapper and ('"' .. wrapper .. '"') or "none",
        wordList and "yes" or "none for this language"
    )
end
