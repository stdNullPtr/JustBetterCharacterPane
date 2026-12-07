-- Keeps README.md in step with the addon.
--
-- The Configuration and Commands tables of the README are generated from the addon itself: it
-- is loaded against the stand-in game client of the tests, and the tables are written from the
-- settings it lists for its control panel and the slash commands it registers. Labels,
-- defaults and descriptions are therefore the ones the player sees in game.
--
--   luajit tools/readme.lua           rewrite the generated tables in README.md
--   luajit tools/readme.lua --check   fail if README.md differs from what would be generated,
--                                     or links to a file that is not in the repository
--
-- tools/check.ps1 runs the check, so the pre-commit hook and CI do too.

local README = "README.md"
local checkOnly = arg[1] == "--check"

local function readFile(path)
    local handle = assert(io.open(path, "rb"))
    local content = handle:read("*a")
    handle:close()
    return (content:gsub("\r\n", "\n"))
end

-- The addon, loaded the way the tests load it.
local game = dofile("tests/fake_game.lua")()
local ns = game.load()

--- Text for a table cell: one line, with the column separator escaped.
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

--- The default of a group of switches, by name: "All except Shoulder", or the names of those on.
local function defaultOfGroup(controls)
    local on, off = {}, {}
    for _, control in ipairs(controls) do
        table.insert(control.default and on or off, control.label)
    end
    if #off == 0 then
        return "All"
    elseif #on == 0 then
        return "None"
    elseif #off < #on then
        return "All except " .. table.concat(off, ", ")
    end
    return table.concat(on, ", ")
end

local function settingsTable()
    local lines = {
        "| Section | Setting | Default | Description |",
        "|---|---|---|---|",
    }
    for _, section in ipairs(ns.Options.sections) do
        local function row(setting, default, description)
            lines[#lines + 1] = ("| %s | %s | %s | %s |"):format(
                cell(section.title),
                cell(setting),
                cell(default),
                cell(description)
            )
        end
        local grouped = {}
        for _, controls in ipairs(section.rows) do
            for _, control in ipairs(controls) do
                grouped[#grouped + 1] = control
            end
        end
        -- The section's switches in the order of the control panel, with its group of small
        -- switches (one per slot) as a single row after the switch that it belongs to.
        for _, control in ipairs(grouped) do
            row(control.label, defaultOf(control), control.tip)
        end
        if section.grid then
            row(section.gridTitle, defaultOfGroup(section.grid), section.grid[1].tip)
        end
    end
    return table.concat(lines, "\n")
end

local function commandsTable()
    local lines = {
        "| Command | Description |",
        "|---|---|",
    }
    for _, help in ipairs(ns.CommandHelp()) do
        -- One help text can describe several forms of a command, one per line.
        for line in (help .. "\n"):gmatch("%s*(.-)\n") do
            local command, description = line:match("^(/.-) %- (.+)$")
            if command then
                lines[#lines + 1] = ("| `%s` | %s |"):format(cell(command), cell(sentence(description)))
            end
        end
    end
    return table.concat(lines, "\n")
end

local BLOCKS = {
    { name = "settings", render = settingsTable },
    { name = "commands", render = commandsTable },
}

--- The README with each generated block replaced by what the addon says now.
local function generate(text)
    for _, block in ipairs(BLOCKS) do
        local first = ("<!-- generated:%s:start -->"):format(block.name)
        local last = ("<!-- generated:%s:end -->"):format(block.name)
        local from, to = text:find(first, 1, true)
        local untilFrom = to and text:find(last, to, true)
        if not (from and untilFrom) then
            error(("%s has no %s ... %s block"):format(README, first, last))
        end
        text = text:sub(1, to) .. "\n" .. block.render() .. "\n" .. text:sub(untilFrom)
    end
    return text
end

--- Relative links and images of the README that point at no file of the repository.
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
