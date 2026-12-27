-- Complete commands, flags, and their values using Cobra's __complete protocol.
local cobra = {}

local function quote(word)
    -- getword() strips surrounding quotes. Reject any remaining quote or control
    -- character. A caret can escape input, and cmd can expand % and ! inside quotes.
    if word:find('["%%!^%c]') then return nil end
    -- The native executable's argv parser needs trailing backslashes doubled
    -- before the closing quote to keep them literal.
    return '"' .. word:gsub('(\\+)$', '%1%1') .. '"'
end

local function command(executable, line_state, word_index)
    -- Check the original text too.  Clink can omit a trailing caret from the parsed words.
    local line = line_state:getline()
    if line:find("^", line_state:getcommandoffset(), true) then return end

    -- Keep 2>nul first so cmd /c won't strip the outer quotes.  These quoting
    -- rules require a native .exe, never a batch file or the user's first word.
    local args = { '2>nul', executable, '__complete' }
    local word
    local flag = ""
    for i = line_state:getcommandwordindex() + 1, word_index do
        local info = line_state:getwordinfo(i)
        -- On first use Clink can insert an empty word at the same offset as
        -- a comma-separated value. Preserve real empty arguments, including "".
        local placeholder = i < word_index and info.length == 0 and not info.quoted
            and info.offset == line_state:getwordinfo(i + 1).offset
        if not info.redir and not placeholder then
            word = line_state:getword(i)
            if i == word_index then
                -- getword() may return only a prefix of the last word.
                -- Cobra needs the text up to the cursor, even when empty.
                word = line:sub(info.offset, line_state:getcursor() - 1)
                if info.quoted then word = word:gsub('"$', '') end
            end
            -- Clink splits --flag=value after the '='. Only rejoin
            -- adjacent words so that an empty value stays empty before a space.
            if i < word_index and word:match("^%-[^=]+=$") and
                    not line:find("^%s", info.offset + info.length) then
                flag = word
            else
                local quoted = quote(flag..word)
                if not quoted then return end
                table.insert(args, quoted)
                flag = ""
            end
        end
    end
    return table.concat(args, " "), word
end

-- ShellCompDirective bits from Cobra's completion protocol.
local directive_bits = {
    error = 1,
    no_space = 2,
    no_file_completion = 4,
    filter_file_extensions = 8,
    filter_directories = 16,
    keep_order = 32,
}

local function parse(lines)
    local directive = tonumber((lines[#lines] or ''):match('^:(%d+)$'))
    if not directive or directive > 63 then return nil end
    local matches = {}
    for i = 1, #lines - 1 do
        local line = lines[i]
        if line ~= '' and line:sub(1, 12) ~= '_activeHelp_' then
            local value, description = line:match('^([^\t]+)\t(.*)$')
            matches[#matches + 1] = { match=value or line, description=description }
        end
    end
    local directives = {}
    for name, bit in pairs(directive_bits) do
        directives[name] = bit32.btest(directive, bit)
    end
    return { matches=matches, directives=directives }
end

local function apply(result, word, builder, list_prefix)
    if not result then return false end
    local directives = result.directives
    if directives.error then return true end
    if directives.no_space then builder:setsuppressappend() end
    if directives.keep_order then builder:setnosort() end
    if directives.filter_directories then
        -- Cobra can optionally name a directory whose children to complete.
        local root = result.matches[1] and result.matches[1].match
        local prefix = root and (root:gsub('[/\\]+$', '') .. '\\') or ''
        for _, match in ipairs(clink.dirmatches(prefix .. word)) do
            if prefix ~= '' then
                if type(match) == 'table' then
                    match.match = match.match:sub(#prefix + 1)
                else
                    match = match:sub(#prefix + 1)
                end
            end
            builder:addmatch(match, 'dir')
        end
        return true
    end
    if directives.filter_file_extensions then
        for _, match in ipairs(clink.filematches(word)) do
            local name = type(match) == 'table' and match.match or match
            local isdir = name:find('[/\\]$') or
                (type(match) == 'table' and (match.type or ''):find('dir', 1, true))
            local accept = isdir
            for _, ext in ipairs(result.matches) do
                local suffix = '.' .. ext.match:gsub('^%.', ''):lower()
                if name:lower():sub(-#suffix) == suffix then accept = true end
            end
            if accept then builder:addmatch(match, isdir and 'dir' or 'file') end
        end
        return true
    end
    if #result.matches == 0 then return directives.no_file_completion end
    -- If Clink already split a list, it replaces only the part after the
    -- last comma. Keep the full values in the cache for subsequent requests.
    if list_prefix:sub(-1) == "," then
        local matches = {}
        for _, item in ipairs(result.matches) do
            if item.match:sub(1, #list_prefix) == list_prefix then
                matches[#matches + 1] = { match=item.match:sub(#list_prefix + 1), description=item.description }
            end
        end
        return matches
    end
    return result.matches
end

-- Return the matcher and its callback separately so a command can use
-- Cobra for selected arguments while retaining its own command tree.
function cobra.argmatcher(name, fullname)
    -- Only use the resolved native executable passed to the completion script.
    if not fullname or path.getname(fullname):lower() ~= name..".exe" then return end
    local executable = quote(fullname)
    if not executable then return end

    local cache = {}
    clink.onbeginedit(function() cache = {} end)

    local function complete(prefix, word_index, line_state, builder)
        -- The query depends on the partial word. Reuse identical requests only
        -- while editing this line, and let Clink filter the matches.
        builder:setvolatile()
        -- Completing a remote path can involve network I/O. Only query the
        -- program for explicit completion, never for a background suggestion.
        local _, ismain = coroutine.running()
        if not ismain then return true end
        local request, word = command(executable, line_state, word_index)
        if not request then return true end
        local result = cache[request]
        if result == nil then
            local pipe = io.popen(request)
            if not pipe then return false end
            local lines = {}
            for line in pipe:lines() do lines[#lines + 1] = line end
            local ok = pipe:close()
            result = ok and parse(lines) or false
            cache[request] = result
        end
        return apply(result, word, builder, prefix)
    end

    return clink.argmatcher(fullname, fullname:sub(1, -5)), complete
end

function cobra.register(name, fullname)
    local matcher, query = cobra.argmatcher(name, fullname)
    if not matcher then return end

    local function complete(word, word_index, line_state, builder)
        builder:setforcequoting()
        return query(word, word_index, line_state, builder)
    end

    -- Use the same callback for --flag=value instead of defaulting to file matches.
    local arguments = { complete, nowordbreakchars=",;+=" }
    local value = clink.argmatcher():addarg(arguments)
    local function onlink(_, _, flag)
        if flag:sub(-1) == "=" then return value end
    end

    matcher:setflagprefix("-")
           :addflags({ complete, onlink=onlink })
           :addarg(arguments)
           :loop()
end

return cobra
