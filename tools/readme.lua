-- Keeps README.md in step with the addon.
--
-- Its Configuration and Commands tables are written from the settings and slash commands of the
-- addon, which is loaded against the stand-in game client of the tests.
--
--   luajit tools/readme.lua           rewrite the generated tables in README.md
--   luajit tools/readme.lua --check   fail if README.md differs from what would be generated,
--                                     or links to a file that is not in the repository

local README = "README.md"
local checkOnly = arg[1] == "--check"

local function readFile(path)
    local handle = assert(io.open(path, "rb"))
    local content = handle:read("*a")
    handle:close()
    return (content:gsub("\r\n", "\n"))
end

local game = dofile("tests/fake_game.lua")()
local ns = game.load()

local function cell(text)
    return (tostring(text):gsub("%s*\n%s*", " "):gsub("|", "\\|"))
end

--- A sentence from a help line's description: "read every slot again" -> "Read every slot again."
local function sentence(text)
    text = text:sub(1, 1):upper() .. text:sub(2)
    if not text:find("[%.%?!]$") then
        text = text .. "."
    end
    return text
end

local function defaultOf(control)
    if control.kind == "slider" then
        return ("%d (%d to %d)"):format(control.default, control.min, control.max)
    end
    return control.default and "On" or "Off"
end

local function markdownTable(header, rows)
    local widths = {}
    for column, text in ipairs(header) do
        widths[column] = #text
    end
    for _, row in ipairs(rows) do
        for column, text in ipairs(row) do
            widths[column] = math.max(widths[column], #text)
        end
    end
    local function line(cells, fill)
        local parts = {}
        for column, text in ipairs(cells) do
            parts[column] = fill and fill:rep(widths[column] + 2)
                or (" " .. text .. (" "):rep(widths[column] - #text + 1))
        end
        return "|" .. table.concat(parts, "|") .. "|"
    end
    local lines = { line(header), line(header, "-") }
    for _, row in ipairs(rows) do
        lines[#lines + 1] = line(row)
    end
    return table.concat(lines, "\n")
end

local function settingsTable()
    local rows = {}
    for _, section in ipairs(ns.Options.sections) do
        for _, controls in ipairs(section.rows) do
            for _, control in ipairs(controls) do
                rows[#rows + 1] =
                    { cell(section.title), cell(control.label), cell(defaultOf(control)), cell(control.tip) }
            end
        end
    end
    return markdownTable({ "Section", "Setting", "Default", "Description" }, rows)
end

local function commandsTable()
    local rows = {}
    for _, help in ipairs(ns.CommandHelp()) do
        -- One help text can describe several forms of a command, one per line.
        for line in (help .. "\n"):gmatch("%s*(.-)\n") do
            local command, description = line:match("^(/.-) %- (.+)$")
            if command then
                rows[#rows + 1] = { ("`%s`"):format(cell(command)), cell(sentence(description)) }
            end
        end
    end
    return markdownTable({ "Command", "Description" }, rows)
end

local BLOCKS = {
    { name = "settings", render = settingsTable },
    { name = "commands", render = commandsTable },
}

local function generate(text)
    for _, block in ipairs(BLOCKS) do
        local first = ("<!-- generated:%s:start -->"):format(block.name)
        local last = ("<!-- generated:%s:end -->"):format(block.name)
        local from, to = text:find(first, 1, true)
        local untilFrom = to and text:find(last, to, true)
        if not (from and untilFrom) then
            error(("%s has no %s ... %s block"):format(README, first, last))
        end
        text = text:sub(1, to) .. "\n\n" .. block.render() .. "\n\n" .. text:sub(untilFrom)
    end
    return text
end

local function brokenLinks(text)
    local broken = {}
    for target in text:gmatch("%]%(([^%)%s]+)%)") do
        local isLocal = not target:find("^%a+:") and not target:find("^#")
        if isLocal then
            local handle = io.open((target:gsub("#.*$", "")), "rb")
            if handle then
                handle:close()
            else
                broken[#broken + 1] = target
            end
        end
    end
    return broken
end

local current = readFile(README)
local wanted = generate(current)

if not checkOnly then
    if wanted ~= current then
        local handle = assert(io.open(README, "wb"))
        handle:write(wanted)
        handle:close()
        print(README .. " updated from the addon")
    else
        print(README .. " is up to date")
    end
    current = wanted
end

local failed = false
if wanted ~= current then
    failed = true
    -- Say where the two first differ, so the cause is plain without a diff tool.
    local have, want = {}, {}
    for line in (current .. "\n"):gmatch("(.-)\n") do
        have[#have + 1] = line
    end
    for line in (wanted .. "\n"):gmatch("(.-)\n") do
        want[#want + 1] = line
    end
    for i = 1, math.max(#have, #want) do
        if have[i] ~= want[i] then
            io.stderr:write(
                ("%s:%d differs from the addon\n  README: %s\n  addon:  %s\n"):format(
                    README,
                    i,
                    have[i] or "(nothing)",
                    want[i] or "(nothing)"
                )
            )
            break
        end
    end
    io.stderr:write("Run tools/check.ps1 -Fix (or luajit tools/readme.lua) to regenerate the tables.\n")
end
for _, target in ipairs(brokenLinks(current)) do
    failed = true
    io.stderr:write(("%s links to %s, which is not in the repository\n"):format(README, target))
end

if failed then
    os.exit(1)
end
if checkOnly then
    print(README .. " matches the addon")
end
