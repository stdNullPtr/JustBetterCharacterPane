-- Reads the addon's saved data from the game folder (written on /reload, logout or exit).
--
--   luajit tools/saved.lua log [n]     last n log lines (default 50)
--   luajit tools/saved.lua debug       the slot dumps (see Debug.lua)
--   luajit tools/saved.lua settings    the saved settings
--   luajit tools/saved.lua files       which saved files exist
--
-- Set JBCP_WOW to the game folder when it is not in the default place.

local ADDON = "JustBetterCharacterPane"
local WOW = os.getenv("JBCP_WOW") or [[C:\Program Files (x86)\World of Warcraft\_forever_]]

local function findSavedFiles()
    local files = {}
    local pipe = assert(io.popen('dir /s /b "' .. WOW .. [[\WTF\Account\]] .. ADDON .. '.lua" 2>nul'))
    for line in pipe:lines() do
        files[#files + 1] = line
    end
    pipe:close()
    return files
end

local function load(path)
    local chunk = assert(loadfile(path))
    local env = {}
    setfenv(chunk, env)
    chunk()
    return env[ADDON .. "DB"]
end

local function dump(value, indent)
    indent = indent or ""
    if type(value) ~= "table" then
        return tostring(value)
    end
    local keys = {}
    for key in pairs(value) do
        keys[#keys + 1] = key
    end
    table.sort(keys, function(a, b)
        if type(a) == type(b) then
            return a < b
        end
        return type(a) == "number"
    end)
    local lines = {}
    for _, key in ipairs(keys) do
        local item = value[key]
        if type(item) == "table" then
            lines[#lines + 1] = indent .. tostring(key) .. ":\n" .. dump(item, indent .. "  ")
        else
            lines[#lines + 1] = indent .. tostring(key) .. " = " .. tostring(item)
        end
    end
    return table.concat(lines, "\n")
end

local command, argument = arg[1] or "log", tonumber(arg[2])
local files = findSavedFiles()
if #files == 0 then
    io.stderr:write("No " .. ADDON .. ".lua under " .. WOW .. "\\WTF. Log in with the addon enabled, then /reload.\n")
    os.exit(1)
end

for _, path in ipairs(files) do
    print("== " .. path)
    local db = load(path)
    -- For "files", and for a file without data yet, the path printed above is the answer.
    local show = db and command or "files"
    if show == "log" then
        local entries, head = db.log.entries or {}, db.log.head or 0
        local total = #entries
        local count = math.min(argument or 50, total)
        for offset = count - 1, 0, -1 do
            local stamp, rest = entries[(head - 1 - offset) % total + 1]:match("^(%d+)|(.*)$")
            print(os.date("%m-%d %H:%M:%S", tonumber(stamp)) .. " " .. rest)
        end
    elseif show == "debug" then
        print(dump(db.debug or {}, "  "))
    elseif show == "settings" then
        print(dump(db.settings or {}, "  "))
    elseif show ~= "files" then
        io.stderr:write("Unknown command: " .. command .. "\n")
        os.exit(2)
    end
end
