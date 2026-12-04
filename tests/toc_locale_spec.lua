-- Every L.KEY used in the addon must be defined in the English locale, and the TOC must list
-- every Lua file. Both mistakes are silent in game.
local t = ...

local ADDON = "JustBetterCharacterPane"
local luaFiles = t.listFiles(ADDON, "%.lua$")

t.test("every locale key used in code is defined in enUS", function()
    local ns = t.loadAddonFile("Locales/enUS.lua", {})
    for _, path in ipairs(luaFiles) do
        for key in t.readFile(path):gmatch("L%.([%u%d_]+)") do
            if rawget(ns.L, key) == nil then
                error(("%s uses L.%s, which enUS.lua does not define"):format(path, key))
            end
        end
    end
end)

t.test("every locale key defined in enUS is used in code", function()
    local ns = t.loadAddonFile("Locales/enUS.lua", {})
    local source = {}
    for _, path in ipairs(luaFiles) do
        if not path:find("Locales/", 1, true) then
            source[#source + 1] = t.readFile(path)
        end
    end
    local code = table.concat(source, "\n")
    for key in pairs(ns.L) do
        if not code:find("L." .. key, 1, true) then
            error("enUS.lua defines L." .. key .. ", which no file uses")
        end
    end
end)

t.test("the TOC lists every Lua file of the addon", function()
    local toc = t.readFile(ADDON .. "/" .. ADDON .. ".toc"):gsub("\\", "/")
    for _, path in ipairs(luaFiles) do
        -- The repository folder and the addon folder have the same name: take what follows the last one.
        local relative = path:match(".*" .. ADDON .. "/(.+)$")
        if not toc:find(relative, 1, true) then
            error(relative .. " is not listed in the TOC")
        end
    end
end)

t.test("the word list for shortening puts a phrase before any shorter phrase it contains", function()
    local ns = t.loadAddonFile("Locales/enUS.lua", {})
    local words = ns.enchantWords.enUS
    for later = 1, #words do
        for earlier = 1, later - 1 do
            local long, short = words[later][1]:lower(), words[earlier][1]:lower()
            if long ~= short and long:find(short, 1, true) then
                error(('"%s" must come before "%s"'):format(words[later][1], words[earlier][1]))
            end
        end
    end
end)
