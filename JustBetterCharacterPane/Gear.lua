local _, ns = ...

local ItemLink, EnchantText, Rules = ns.ItemLink, ns.EnchantText, ns.Rules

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
Gear.visible = visible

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

function Gear.link(unit, slotId)
    return visible(GetInventoryItemLink(unit, slotId))
end

--- @return boolean cached false while the game has not delivered the item's data; it has been asked for
local function readItem(unit, slotId, itemId, itemString, out)
    local cached = C_Item.IsItemDataCachedByID(itemId)
    if not cached then
        C_Item.RequestLoadItemDataByID(itemId)
    end
    -- The item string holds every field of the link (bonus ids, level), so it names the same item.
    out.itemLevel = visible(C_Item.GetDetailedItemLevelInfo(itemString))
    out.quality = visible(GetInventoryItemQuality(unit, slotId))
    local _, _, _, equipLoc, _, classID, subClassID = C_Item.GetItemInfoInstant(itemId)
    out.equipLoc, out.classID, out.subClassID = equipLoc, classID, subClassID
    return cached
end

--- Right after an inspect an item can have its id and no link yet. Without this the slot looks empty.
function Gear.itemId(unit, slotId)
    return visible(GetInventoryItemID(unit, slotId))
end

--- What a gear score needs of everything a unit wears.
--- @return table items Slot id -> { link, itemLevel, quality, equipLoc }
--- @return table? pending Item id -> true for the items whose link or data is on its way
function Gear.worn(unit)
    local items, pending = {}, nil
    for slotId in pairs(Rules.kindOfSlot) do
        local link = Gear.link(unit, slotId)
        local itemId, _, itemString = ItemLink.parse(link)
        if itemId and itemString then
            local item = { link = link }
            if not readItem(unit, slotId, itemId, itemString, item) then
                pending = pending or {}
                pending[itemId] = true
            end
            items[slotId] = item
        else
            itemId = Gear.itemId(unit, slotId)
            if itemId then
                C_Item.RequestLoadItemDataByID(itemId)
                pending = pending or {}
                pending[itemId] = true
            end
        end
    end
    return items, pending
end

--- `out.pending` is true while the game has not delivered all the item's data yet.
--- @return boolean hasItem false for an empty slot
function Gear.read(unit, slotId, out)
    local link = Gear.link(unit, slotId)
    local itemId, enchantId, itemString = ItemLink.parse(link)
    if not itemId or not itemString then
        return false
    end
    out.link, out.itemId, out.enchantId = link, itemId, enchantId

    local cached = readItem(unit, slotId, itemId, itemString, out)
    out.pending = not cached
    local isWeapon = out.classID == Enum.ItemClass.Weapon
    out.takesScope = isWeapon and scoped[out.subClassID] == true
    out.isFishingPole = isWeapon and out.subClassID == Enum.ItemWeaponSubclass.Fishingpole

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

function Gear.unitLevel(unit)
    return visible(UnitLevel(unit))
end

function Gear.isHunter(unit)
    return visible(UnitClassBase(unit)) == "HUNTER"
end

function Gear.guid(unit)
    return visible(UnitGUID(unit))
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
