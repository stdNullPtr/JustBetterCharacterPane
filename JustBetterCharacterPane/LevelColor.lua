-- Colours an item level by how high it is for the character wearing the item: grey for gear the
-- character has far outgrown, then white, green and blue, up to purple for the best there is.
-- Between two of those the colour blends, so every level looks a little different.
-- Pure Lua: no game API, so it runs in tests.
--
-- The measure is the item's level minus the character's level ("lead"). The game has no scale of
-- its own for this, so the anchors live here. Source: the item database of the wowsims Forever
-- simulator (version 1.0.23), read on 2026-12-04:
--   * Below level 60 an item's level is its required level + 5 (10th to 90th percentile of 4,848
--     green, blue and epic items). A levelling character's newest gear therefore leads by up to 5
--     and gear at lead 0 is five levels old.
--   * Gear requiring level 60 has item level 60 to 70 in the first phase (median 65). Raid gear of
--     later phases runs from 71 to 92; all of it gets the top colour.
local _, ns = ...

local LevelColor = {}
ns.LevelColor = LevelColor

--- The lead at which each of the five colours is reached, worst to best.
LevelColor.LEADS = { -15, -10, -5, 0, 10 }

--- The game's quality colours for poor, common, uncommon, rare and epic items, used when the
--- client does not hand out its own (which a player may have changed in the game's settings).
LevelColor.STANDARD = {
    { 0.62, 0.62, 0.62 },
    { 1.00, 1.00, 1.00 },
    { 0.12, 1.00, 0.00 },
    { 0.00, 0.44, 0.87 },
    { 0.64, 0.21, 0.93 },
}

--- @param lead number Item level minus character level
--- @param palette table[] Five colours { red, green, blue }, worst to best
--- @return number red
--- @return number green
--- @return number blue
function LevelColor.blend(lead, palette)
    local leads = LevelColor.LEADS
    local count = #leads
    if lead <= leads[1] then
        return palette[1][1], palette[1][2], palette[1][3]
    end
    for i = 2, count do
        if lead <= leads[i] then
            local from, to = palette[i - 1], palette[i]
            local share = (lead - leads[i - 1]) / (leads[i] - leads[i - 1])
            return from[1] + (to[1] - from[1]) * share,
                from[2] + (to[2] - from[2]) * share,
                from[3] + (to[3] - from[3]) * share
        end
    end
    return palette[count][1], palette[count][2], palette[count][3]
end
