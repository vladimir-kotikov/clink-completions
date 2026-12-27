-- Clink passes the resolved executable path when it loads this completion.
local fullname = ...
if not fullname or path.getname(fullname):lower() ~= "avrdude.exe" or fullname:find('["%%!^%c]') then
    return
end

require("arghelper")

-- Keep redirection first so cmd /c preserves the quotes around the native
-- executable. AVRDUDE prints help and lists on stderr. Only run fixed queries,
-- never replay the command line (which may include erase or write operations).
local command = '2>&1 "'..fullname..'" '
-- Older Arduino packages need an explicit path to their bundled config.
local dir = path.getdirectory(fullname)
local config = path.join(dir, [[..\etc\avrdude.conf]])
if os.isfile(config) and not os.isfile(path.join(dir, "avrdude.conf")) then
    command = command..'-C "'..config..'" '
end

local lists = {}
local function get_list(args, matches)
    if lists[args] then return lists[args] end
    local f = io.popen(command..args)
    if not f then return matches end
    for line in f:lines() do
        local id, desc = line:match("^%s*([%w_.-]+)%s+=%s+(.+)")
        if id then
            table.insert(matches, { match=id, description=desc })
            if args == "-p ?" then
                -- Newer builds also accept the full part name.
                local name = desc:match("^([%w_.-]+)[, ]")
                if name then table.insert(matches, { match=name, description=id }) end
            end
        end
    end
    f:close()
    lists[args] = matches
    return matches
end

local has_serial_adapters
local function ports()
    local matches = { "usb" }
    -- Some Windows builds lack libserialport, so -P ?s cannot list COM ports.
    local f = io.popen([[2>nul "%SystemRoot%\System32\reg.exe" query HKLM\HARDWARE\DEVICEMAP\SERIALCOMM]])
    if f then
        for line in f:lines() do
            local port = line:match("%s(COM%d+)%s*$")
            if port then table.insert(matches, port) end
        end
        f:close()
    end
    if has_serial_adapters then
        for _, adapter in ipairs(get_list("-P ?sa", { "?s", "?sa" })) do
            table.insert(matches, adapter)
        end
    end
    return matches
end

local function files(word, prefix)
    local matches = clink.filematches(word)
    for _, m in ipairs(matches) do
        m.match = prefix..m.match
    end
    return matches
end

local memories = {
    "flash", "eeprom", "fuse", "lfuse", "hfuse", "efuse", "lock", "signature",
    "calibration", "fuses", "lockbits", "usersig", "prodsig", "boot", "application",
    "sigrow", "userrow", "sernum", "sram", "io", "all",
}
local operations = { r="Read", w="Write", v="Verify" }
local formats = {
    i="Intel Hex", I="Intel Hex with comments", s="Motorola S-record", r="Raw binary",
    e="ELF", m="Immediate", a="Auto-detect", d="Decimal", h="Hexadecimal", o="Octal", b="Binary",
}

local function operation(word, prefix)
    local matches = {}
    local op, file = word:match("^([rwv]:)(.*)$")
    if not op then
        for key, desc in pairs(operations) do
            table.insert(matches, { match=prefix..key..":", description=desc, suppressappend=true })
        end
        return matches
    end

    -- A drive letter can also be followed by a colon.
    prefix = prefix..op
    local base = file:match("^(.+:)[^:]*$")
    if not base or base:match("^%a:$") then return files(file, prefix) end
    for fmt, desc in pairs(formats) do
        if op ~= "r:" or not fmt:find("[aem]") then
            table.insert(matches, { match=prefix..base..fmt, description=desc })
        end
    end
    return matches
end

local function memory(word)
    local mem, rest = word:match("^([^:]+:)(.*)$")
    if mem and not mem:match("^%a:$") then return operation(rest, mem) end

    -- A filename alone is shorthand for writing flash.
    local prefix = word:match("^.*,") or ""
    local matches = prefix == "" and clink.filematches(word) or {}
    for _, name in ipairs(memories) do
        table.insert(matches, { match=prefix..name..":", suppressappend=true })
    end
    return matches
end

local values = {
    ["-p"] = function() return get_list("-p ?", { "?" }) end,
    ["-c"] = function() return get_list("-c ?", { "?", "?type" }) end,
    ["-P"] = ports,
    ["-U"] = memory,
    ["-C"] = function(word)
        if word:sub(1, 1) == "+" then return files(word:sub(2), "+") end
        return clink.filematches(word)
    end,
    ["-l"] = clink.filematches,
    ["-b"] = { "9600", "19200", "38400", "57600", "115200", "230400", "250000" },
    ["-B"] = { fromhistory=true },
    ["-Y"] = { fromhistory=true },
    ["-i"] = { fromhistory=true },
    ["-E"] = { "help", "reset", "noreset", "vcc", "novcc", "d_high", "d_low", loopchars="," },
    ["-T"] = { "help", "dump", "write", "erase", "part", "sig", "quit", fromhistory=true },
    ["-x"] = { "help", fromhistory=true },
}

-- Clink can pass just the directory portion of the word. Use the full
-- text up to the cursor to identify the field of a memory operation.
local function current_word(index, line_state)
    local info = line_state:getwordinfo(index)
    local word = line_state:getline():sub(info.offset, line_state:getcursor() - 1)
    return (word:gsub('"', ''))
end

local function argument(value)
    if type(value) == "table" or value == ports or value == clink.filematches then
        return clink.argmatcher():addarg(value)
    end
    return clink.argmatcher():addarg({
        nowordbreakchars=",;+",
        function(_, index, line_state, builder)
            builder:setvolatile()
            return value(current_word(index, line_state))
        end,
    })
end

-- Also accept short options with no intervening space, e.g. -pm328p.
local function attached(_, index, line_state, builder)
    builder:setvolatile()
    local word = current_word(index, line_state)
    local flag = word:sub(1, 2)
    local value = values[flag]
    if not value or #word <= 2 then return {} end

    local matches = {}
    local items = type(value) == "function" and value(word:sub(3)) or value
    for _, item in ipairs(items) do
        if type(item) == "string" then
            table.insert(matches, flag..item)
        else
            table.insert(matches, {
                match=flag..item.match, type=item.type,
                description=item.description, suppressappend=item.suppressappend,
            })
        end
    end
    return matches
end

-- Older builds only list short options. Newer builds show both spellings
-- together. Keep the first entry for options with multiple usage lines.
local function init(matcher)
    local f = io.popen(command.."-?")
    if not f then return end
    -- Clink splits an attached -Uflash: from the following operation.
    local op = argument(function(word) return operation(word, "") end)
    local function onlink(_, _, flag)
        if flag:match("^%-U.+:$") then return op end
    end
    local flags = { attached, onlink=onlink }
    local seen = {}
    for line in f:lines() do
        local flag, text = line:match("^%s+(%-%S+)%s+(.+)")
        if flag and not seen[flag] then
            seen[flag] = true
            local long = text:match("^%-%-%S+")
            if long then text = text:sub(#long + 1):gsub("^%s+", "") end
            if flag == "-P" then has_serial_adapters = text:find("?sa", 1, true) end
            local value = values[flag]
            if value then
                local link = argument(value)
                local arg, desc = text:match("^(%S+)%s+(.+)")
                if not arg then
                    arg = text
                    desc = (f:read() or ""):match("^%s+(.+)") or ""
                end
                table.insert(flags, { flag..link, " "..arg, desc })
                if long then table.insert(flags, { long..link, " "..arg, desc, opteq=true }) end
            else
                table.insert(flags, { flag, text })
                if long then table.insert(flags, { long, text }) end
            end
        end
    end
    f:close()
    -- AVRDUDE has no positional arguments. Offer flags before the first dash, too.
    matcher:_addexflags(flags):_addexarg(flags):nofiles()
end

clink.argmatcher(fullname, fullname:sub(1, -5)):setdelayinit(init)
