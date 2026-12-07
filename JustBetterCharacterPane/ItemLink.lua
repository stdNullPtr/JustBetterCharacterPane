-- Reads item links. Pure Lua: no game API, so it runs in tests.
--
-- An item link carries an item string, "item:<id>:<enchant>:<gem1>:...". The enchant is the second
-- field. In Forever a random suffix is a bonus id further along, which this addon does not need.
local _, ns = ...

local ItemLink = {}
ns.ItemLink = ItemLink

--- @param link any An item link or a bare item string.
--- @return number? itemId
--- @return number? enchantId nil when the item has no enchant
--- @return string? itemString The "item:..." part of the link
function ItemLink.parse(link)
    if type(link) ~= "string" then
        return nil
    end
    -- Newer clients colour links with a colon in the colour code, so cut the item string out first.
    local itemString = link:match("item:[%-%d:]*")
    if not itemString then
        return nil
    end
    local id, enchant = itemString:match("^item:(%-?%d*):?(%-?%d*)")
    local itemId, enchantId = tonumber(id), tonumber(enchant)
    if not itemId then
        return nil
    end
    if enchantId == 0 then
        enchantId = nil
    end
    return itemId, enchantId, itemString
end

--- The same item without its enchant, to compare the two tooltips.
--- @param itemString string
--- @return string
function ItemLink.withoutEnchant(itemString)
    return (itemString:gsub("^(item:%-?%d*):%-?%d+", "%1:", 1))
end
