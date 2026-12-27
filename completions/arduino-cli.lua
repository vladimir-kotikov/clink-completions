-- Ask the installed Arduino CLI for commands, flags, and values such as board IDs.
-- Clink v1.5.3+ passes the resolved executable to the completion script.
local fullname = ...
local unsafe = '["%%!^%c]'
if not fullname or path.getname(fullname):lower() ~= "arduino-cli.exe" or fullname:find(unsafe) then
    return
end

local function get_command(line_state, word_index)
    -- Check the original text too.  Clink can omit a trailing caret from the parsed words.
    local line = line_state:getline()
    if line:find("^", line_state:getcommandoffset(), true) then return end

    -- Keep 2>nul first so cmd /c won't strip the outer quotes.  These quoting
    -- rules require a native .exe, never a batch file or the user's first word.
    local args = { '2>nul "'..fullname..'" __complete' }
    local flag = ""
    for i = line_state:getcommandwordindex() + 1, word_index do
        local info = line_state:getwordinfo(i)
        if not info.redir then
            local word = line_state:getword(i)
            if i == word_index then
                -- As in winget.lua, Clink may give us only the prefix of the
                -- last word.  Cobra needs it up to the cursor, even when empty.
                word = line:sub(info.offset, line_state:getcursor() - 1)
                if info.quoted then word = word:gsub('"$', '') end
            end
            -- getword() strips surrounding quotes.  Reject any remaining quote or
            -- control character.  cmd can expand % and ! even inside double quotes.
            if word:find(unsafe) then return end
            -- Clink splits -b=value and --fqbn=value after the '='.  Only rejoin
            -- adjacent words so that an empty value stays empty before a space.
            if i < word_index and word:match("^%-[^=]+=$") and
                    not line:find("^%s", info.offset + info.length) then
                flag = word
            else
                -- Double trailing backslashes before the closing quote for native argv.
                table.insert(args, '"'..flag..word:gsub('(\\+)$', '%1%1')..'"')
                flag = ""
            end
        end
    end
    return table.concat(args, " ")
end

-- ShellCompDirective bits from https://github.com/spf13/cobra/blob/v1.10.2/completions.go
local error_result, no_space, no_files, keep_order = 1, 2, 4, 32

local function complete(_, word_index, line_state, builder)
    -- The query depends on the partial word, which changes as the user types.
    builder:setvolatile()
    local command = get_command(line_state, word_index)
    if not command then return true end
    local f = io.popen(command)
    if not f then return false end

    local matches = {}
    local directive
    for line in f:lines() do
        directive = tonumber(line:match("^:(%d+)$"))
        if not directive and line ~= "" and not line:find("^_activeHelp_") then
            local value, desc = line:match("^([^\t]+)\t(.*)$")
            table.insert(matches, { match=value or line, description=desc })
        end
    end
    f:close()

    if not directive or bit32.btest(directive, error_result) then return true end
    if bit32.btest(directive, no_space) then builder:setsuppressappend() end
    if bit32.btest(directive, keep_order) then builder:setnosort() end
    if #matches == 0 then return bit32.btest(directive, no_files) end
    builder:setforcequoting()
    return matches
end

-- Use the same callback for --flag=value instead of defaulting to file matches.
local arguments = { complete, nowordbreakchars=",;+=" }
local value = clink.argmatcher():addarg(arguments)
local function onlink(_, _, flag)
    if flag:sub(-1) == "=" then return value end
end

clink.argmatcher(fullname, fullname:sub(1, -5))
:setflagprefix("-")
:addflags({ complete, onlink=onlink })
:addarg(arguments)
:loop()
