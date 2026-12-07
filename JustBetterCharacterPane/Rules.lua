-- Which gear slots can hold an enchant in World of Warcraft: Forever.
-- Pure Lua: no game API, so it runs in tests.
--
-- The game has no call that says "this item could be enchanted", so the list lives here.
-- Source: the enchant list of the wowsims Forever simulator (its item database, version 1.0.23),
-- read on 2026-12-04, grouped by the item type each enchant applies to:
--   head, legs     Arcanums (Dire Maul), and legs also armor kits
--   neck           5 necklace enchants (new in Forever)
--   shoulder       only the Argent Dawn resistance mantles, so not expected by default
--   back, chest, wrist, hands, feet   enchants; chest, hands and feet also armor kits
--   main hand      weapon enchants; a fishing pole is not expected to have one
--   off hand       weapons, shields (enchants and spikes) and held items (3 off-hand enchants)
--   ranged         scopes, on bows, guns and crossbows only
--   waist, finger, trinket   nothing
-- A later phase adds more (shoulder and head enchants from Zul'Gurub and Naxxramas): update
-- `defaults` then. Players can override any entry in the settings.
local _, ns = ...

local Rules = {}
ns.Rules = Rules

--- Inventory slot id -> slot kind. Shirt (4) and tabard (19) are not gear and have no kind.
Rules.kindOfSlot = {
    [1] = "HEAD",
    [2] = "NECK",
    [3] = "SHOULDER",
    [5] = "CHEST",
    [6] = "WAIST",
    [7] = "LEGS",
    [8] = "FEET",
    [9] = "WRIST",
    [10] = "HANDS",
    [11] = "FINGER",
    [12] = "FINGER",
    [13] = "TRINKET",
    [14] = "TRINKET",
    [15] = "BACK",
    [16] = "MAINHAND",
    [17] = "OFFHAND",
    [18] = "RANGED",
}

--- Slot kind -> whether an item there is expected to be enchanted.
Rules.defaults = {
    HEAD = true,
    NECK = true,
    SHOULDER = false,
    BACK = true,
    CHEST = true,
    WRIST = true,
    HANDS = true,
    WAIST = false,
    LEGS = true,
    FEET = true,
    FINGER = false,
    TRINKET = false,
    MAINHAND = true,
    OFFHAND = true,
    RANGED = true,
}

--- @param kind string? A slot kind from `kindOfSlot`
--- @param takesScope boolean The item is a bow, gun or crossbow
--- @param isFishingPole boolean
--- @param overrides table? Slot kind -> boolean, the player's own choices
--- @return boolean
function Rules.expectsEnchant(kind, takesScope, isFishingPole, overrides)
    if not kind then
        return false
    end
    local expected = overrides and overrides[kind]
    if expected == nil then
        expected = Rules.defaults[kind]
    end
    if not expected then
        return false
    end
    if kind == "RANGED" then
        -- Wands, thrown weapons and relics (librams, idols, totems) take nothing.
        return takesScope
    end
    if kind == "MAINHAND" then
        return not isFishingPole
    end
    return true
end
