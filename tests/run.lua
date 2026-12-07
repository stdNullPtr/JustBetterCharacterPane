-- Test runner. Runs every tests/*_spec.lua under LuaJIT (Lua 5.1 semantics, like the game).
--
--   luajit tests/run.lua
--
-- A spec file receives the helper table `t` as its first argument and calls t.test(name, fn).

local t = {}
local passed, failures = 0, {}

function t.test(name, fn)
    local ok, err = xpcall(fn, debug.traceback)
    if ok then
        passed = passed + 1
    else
        failures[#failures + 1] = name .. "\n" .. err
    end
end

function t.equal(actual, expected, label)
    if actual ~= expected then
        error(("%s: expected %s, got %s"):format(label or "value", tostring(expected), tostring(actual)), 2)
    end
end

--- Loads one addon file the way the game does: with the addon name and the shared namespace.
function t.loadAddonFile(path, ns)
    local chunk = assert(loadfile("JustBetterCharacterPane/" .. path))
    chunk("JustBetterCharacterPane", ns)
    return ns
end

function t.readFile(path)
    local handle = assert(io.open(path, "rb"))
    local content = handle:read("*a")
    handle:close()
    return content
end

--- Lists files below `dir` whose name matches the Lua pattern, with forward slashes.
function t.listFiles(dir, pattern)
    local files = {}
    local pipe = assert(io.popen('dir /s /b "' .. dir:gsub("/", "\\") .. '"'))
    for line in pipe:lines() do
        line = line:gsub("\\", "/")
        if line:match(pattern) then
            files[#files + 1] = line
        end
    end
    pipe:close()
    table.sort(files)
    return files
end

local specs = t.listFiles("tests", "_spec%.lua$")
for _, spec in ipairs(specs) do
    assert(loadfile(spec))(t)
end

for _, failure in ipairs(failures) do
    io.stderr:write("FAIL " .. failure .. "\n\n")
end
print(("%d passed, %d failed, %d spec files"):format(passed, #failures, #specs))
os.exit(#failures == 0 and #specs > 0 and 0 or 1)
