require("arghelper")

local value = clink.argmatcher():addarg({fromhistory=true})
local file = clink.argmatcher():addarg(clink.filematches)
local dir = clink.argmatcher():addarg(clink.dirmatches)
local define = clink.argmatcher():addarg({
    loopchars="=", fromhistory=true,
    "auto_prepend_file=", "date.timezone=", "display_errors=", "error_reporting=", "extension=",
    "extension_dir=", "include_path=", "log_errors=", "max_execution_time=", "memory_limit=",
    "opcache.enable_cli=", "short_open_tag=", "variables_order=", "zend_extension=",
})

-- Local scripts also work without a standalone launcher on PATH.
local function script_matcher(_, _, word)
    local name = path.getname(word):lower()
    if name == "artisan" then
        return require("php_artisan")
    elseif name == "composer.phar" then
        return require("php_composer")
    end
end

local script = {clink.filematches, onlink=script_matcher}

clink.argmatcher("php")
:setflagsanywhere(false)
:setendofflags()
:_addexflags({
    opteq=true,
    "-a", "--interactive", "-C", "--no-chdir", "-n", "--no-php-ini",
    "-c"..file, "--php-ini"..file, "-d"..define, "--define"..define,
    "-e", "--profile-info", "-f", "--file="..clink.argmatcher():addarg(script),
    "-h", "--help", "-?", "--usage",
    "-i", "--info", "-l", "--syntax-check", "-m", "--modules", "-q", "--no-header",
    "-r"..value, "--run"..value, "-B"..value, "--process-begin"..value,
    "-R"..value, "--process-code"..value, "-F"..file, "--process-file"..file,
    "-E"..value, "--process-end"..value, "-H", "--hide-args",
    "-S"..value, "--server"..value, "-t"..dir, "--docroot"..dir,
    "-s", "--syntax-highlight", "--syntax-highlighting", "-v", "--version", "-w", "--strip",
    "--ini", { "--ini="..clink.argmatcher():addarg({"diff"}), opteq=false },
    "--rf"..value, "--rfunction"..value, "--rc"..value, "--rclass"..value,
    "--re"..value, "--rextension"..value, "--rz"..value, "--rzendextension"..value,
    "--ri"..value, "--rextinfo"..value, "--repeat"..value,
})
:addarg(script)
