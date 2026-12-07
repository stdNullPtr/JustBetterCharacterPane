-- Turns the enchant line of an item tooltip into the short text shown next to a slot.
-- Pure Lua: no game API, so it runs in tests.
local _, ns = ...

local EnchantText = {}
ns.EnchantText = EnchantText

local function escapePattern(text)
    return (text:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0"))
end

--- Removes what the game may embed in tooltip text: colour codes, textures and atlas markup.
--- @param text string
--- @return string
function EnchantText.plain(text)
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[%w_]+:", ""):gsub("|r", "")
    text = text:gsub("|T.-|t", ""):gsub("|A.-|a", "")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

--- Returns the text inside a wrapper such as "Enchanted: %s", or the text itself when the wrapper
--- does not match. The wrapper is the game's own format string, so this works in every language.
--- @param text string
--- @param wrapper string?
--- @return string
function EnchantText.unwrap(text, wrapper)
    if not wrapper then
        return text
    end
    local before, after = wrapper:match("^(.-)%%s(.*)$")
    if not before then
        return text
    end
    return text:match("^" .. escapePattern(before) .. "(.-)" .. escapePattern(after) .. "$") or text
end

--- Prepares a word list ({ phrase, replacement }, longer phrases first) for `shorten`.
--- @param words table[]
--- @return table[]
function EnchantText.compile(words)
    local compiled = {}
    for i = 1, #words do
        local phrase, replacement = words[i][1], words[i][2]
        -- Each letter matches in either case; the frontiers keep "Spirit" from matching "Spirited".
        local pattern = escapePattern(phrase):gsub("%a", function(letter)
            return "[" .. letter:lower() .. letter:upper() .. "]"
        end)
        compiled[i] = { "%f[%w]" .. pattern .. "%f[%W]", (replacement:gsub("%%", "%%%%")) }
    end
    return compiled
end

--- Shortens enchant text: "+7 Stamina" becomes "+7 Sta", "Defense +5" becomes "+5 Def", and
--- "Spell Power +4 and Armor +24" becomes "+4 SP, +24 Armor".
--- @param text string
--- @param compiled table[]? From `compile`; nil leaves the words as they are.
--- @return string
function EnchantText.shorten(text, compiled)
    if compiled then
        for i = 1, #compiled do
            text = text:gsub(compiled[i][1], compiled[i][2])
        end
    end
    -- "Scope (+7 Dmg)" says no more than "+7 Dmg": where a name is followed by an amount in
    -- brackets, the amount is the enchant. ("Thorium Spike (20-30)" keeps its name: without
    -- it the range would mean nothing.)
    text = text:match("^[^%(%)]-%s*%(([+-]%d+%%?%s[^%(%)]+)%)$") or text
    -- The game writes the amount before the name for some enchants and after it for others. An
    -- enchant with two effects arrives here with a comma between them (the word list turns "and"
    -- into one). In each part a trailing amount moves to the front, so all enchants read alike.
    local parts = {}
    for raw in (text .. ","):gmatch("%s*([^,]*),") do
        local part = raw:gsub("%s+$", "")
        local name, amount = part:match("^(%D-)%s*([+-]%d+%%?)$")
        if name and name ~= "" then
            part = amount .. " " .. name
        end
        parts[#parts + 1] = part
    end
    return (table.concat(parts, ", "):gsub("%s+", " "))
end

--- Finds the enchant line among tooltip lines.
--- @param lines table[] { text = string, type = number? } of the item as worn
--- @param enchantLineType number? The game's line type for a permanent enchant, when it has one
--- @param bareLines table[]? Lines of the same item without its enchant
--- @return string? text
--- @return string how "type", "diff" or "none"
function EnchantText.pick(lines, enchantLineType, bareLines)
    if enchantLineType then
        for i = 1, #lines do
            if lines[i].type == enchantLineType then
                return lines[i].text, "type"
            end
        end
    end
    if bareLines then
        -- The enchant line is the first line the enchanted item has and the bare item does not.
        local unmatched = {}
        for i = 1, #bareLines do
            local text = bareLines[i].text
            unmatched[text] = (unmatched[text] or 0) + 1
        end
        for i = 1, #lines do
            local text = lines[i].text
            if (unmatched[text] or 0) > 0 then
                unmatched[text] = unmatched[text] - 1
            else
                return text, "diff"
            end
        end
    end
    return nil, "none"
end
