-- The GearScore formula, so that the number matches the one other addons show. Source: TacoTip 1.2.5, which has it
-- from GearScoreLite. Its licence is in LICENSE-TacoTip.txt. The figures are the ones for item levels below 100,
-- which covers every item in Forever.
local _, ns = ...

local GearScore = {}
ns.GearScore = GearScore

local SCALE = 1.8618
local MAIN_HAND, OFF_HAND, RANGED = 16, 17, 18

-- Item quality -> its line: (level - base) / divisor. Poor and common items score nothing.
local QUALITY = {
    [2] = { base = 8, divisor = 2, factor = 1 },
    [3] = { base = 0.75, divisor = 1.8, factor = 1 },
    [4] = { base = 0.25, divisor = 1.6275, factor = 1 },
    [5] = { base = 0.25, divisor = 1.6275, factor = 1.3 },
}

local WEIGHT = {
    INVTYPE_HEAD = 1,
    INVTYPE_NECK = 0.5625,
    INVTYPE_SHOULDER = 0.75,
    INVTYPE_CLOAK = 0.5625,
    INVTYPE_CHEST = 1,
    INVTYPE_ROBE = 1,
    INVTYPE_WRIST = 0.5625,
    INVTYPE_HAND = 0.75,
    INVTYPE_WAIST = 0.75,
    INVTYPE_LEGS = 1,
    INVTYPE_FEET = 0.75,
    INVTYPE_FINGER = 0.5625,
    INVTYPE_TRINKET = 0.5625,
    INVTYPE_WEAPON = 1,
    INVTYPE_WEAPONMAINHAND = 1,
    INVTYPE_WEAPONOFFHAND = 1,
    INVTYPE_HOLDABLE = 1,
    INVTYPE_SHIELD = 1,
    INVTYPE_2HWEAPON = 2,
    INVTYPE_RANGED = 0.3164,
    INVTYPE_RANGEDRIGHT = 0.3164,
    INVTYPE_THROWN = 0.3164,
    INVTYPE_RELIC = 0.3164,
}

-- A hunter's ranged weapon counts like a two-hander and the melee weapons like a ranged slot.
local HUNTER_RANGED, HUNTER_MELEE = 5.3224, 0.3164

local STEP = 200
-- The steps below have the game's quality colours, poor to legendary. Legendary is here for a client that has none.
GearScore.TOP_COLORS = { [6] = { 1, 0.5, 0 }, [7] = { 1, 0.15, 0.15 } }
local LAST_STEP = 7

--- @param equipLoc string? The item's INVTYPE name
--- @return boolean isGear false for what goes in no gear slot, and for shirts, tabards, bags and ammunition
function GearScore.isGear(equipLoc)
    return WEIGHT[equipLoc] ~= nil
end

--- @param itemLevel number
--- @param quality number
--- @param equipLoc string The item's INVTYPE name
--- @return number
function GearScore.item(itemLevel, quality, equipLoc)
    local line, weight = QUALITY[quality], WEIGHT[equipLoc]
    if not line or not weight then
        return 0
    end
    return math.max(0, math.floor((itemLevel - line.base) / line.divisor * weight * SCALE * line.factor))
end

--- @param items table Slot id -> { link, itemLevel, quality, equipLoc }; an empty slot has no link, and
---   `awaited` is set where an item is worn whose link the game has not delivered
--- @param isHunter boolean
--- @return number? total nil without any scored item, or while an item's data is missing
function GearScore.total(items, isHunter)
    local bothHands = items[MAIN_HAND] and items[MAIN_HAND].link and items[OFF_HAND] and items[OFF_HAND].link
    local meleeFactor = isHunter and items[RANGED] and items[RANGED].link and HUNTER_MELEE or 1
    local total = 0
    for slotId, item in pairs(items) do
        if item.link then
            if not (item.itemLevel and item.quality and item.equipLoc) then
                return nil
            end
            local score = GearScore.item(item.itemLevel, item.quality, item.equipLoc)
            if slotId == MAIN_HAND or slotId == OFF_HAND then
                score = score * meleeFactor
                if bothHands and item.equipLoc == "INVTYPE_2HWEAPON" then
                    score = score / 2
                end
            elseif slotId == RANGED and isHunter then
                score = score * HUNTER_RANGED
            end
            total = total + score
        elseif item.awaited then
            return nil
        end
    end
    if total <= 0 then
        return nil
    end
    return math.max(1, math.floor(total))
end

--- @return number step 1 to 7, worst to best
function GearScore.step(score)
    return math.max(1, math.min(LAST_STEP, math.ceil(score / STEP)))
end
