require("arghelper")

local value = clink.argmatcher():addarg({fromhistory=true})
local file = clink.argmatcher():addarg(clink.filematches)
local format = clink.argmatcher():addarg({"txt", "xml", "json", "md"})
local dir = clink.argmatcher():addarg(clink.dirmatches)
local working_dir = clink.argmatcher():addarg({
    clink.dirmatches,
    onarg=function(_, word, _, _, user_data)
        if user_data and user_data.shared_user_data then
            user_data.shared_user_data.composer_dir = word
        end
    end,
})
local output = clink.argmatcher():addarg({"text", "json"})
local archive = clink.argmatcher():addarg({"tar", "tar.gz", "tar.bz2", "zip"})
local audit = clink.argmatcher():addarg({"table", "plain", "json", "summary"})
local licenses = clink.argmatcher():addarg({"text", "json", "summary"})
local install = clink.argmatcher():addarg({"dist", "source", "auto"})
local stability = clink.argmatcher():addarg({"stable", "RC", "beta", "alpha", "dev"})
local abandoned = clink.argmatcher():addarg({"ignore", "report", "fail"})
local severity = clink.argmatcher():addarg({"low", "medium", "high", "critical"})
local package_type = clink.argmatcher():addarg({"library", "project", "metapackage", "composer-plugin"})

-- Read names only. Invoking Composer here could run plugins from the current project.
local json = require("JSON"):new()
local function project_names(...)
    local sections = {...}
    return function(_, _, _, _, user_data)
        local context = user_data and user_data.shared_user_data or {}
        local dir_name = context.composer_dir or "."
        if context.composer_global then
            dir_name = os.getenv("COMPOSER_HOME") or path.join(os.getenv("APPDATA"), "Composer")
        end
        if dir_name:find("^[/\\][/\\]") then return {} end

        local f = io.open(path.join(dir_name, "composer.json"), "rb")
        if not f then return {} end
        local text = f:read(1024 * 1024)
        f:close()
        if not text then return {} end
        local ok, project = pcall(json.decode, json, text)
        if not ok or type(project) ~= "table" then return {} end

        local names = {}
        for _, section in ipairs(sections) do
            if type(project[section]) == "table" then
                for name in pairs(project[section]) do
                    if type(name) == "string" and name:match("^[%w_][%w_./:-]*$") then
                        table.insert(names, name)
                    end
                end
            end
        end
        return names
    end
end

local scripts = project_names("scripts")
local packages = project_names("require", "require-dev")

local common = {
    opteq=true,
    "-h", "--help", "-q", "--quiet", "-v", "-vv", "-vvv", "--verbose", "-V", "--version", "--ansi", "--no-ansi",
    "-n", "--no-interaction", "--profile", "--no-plugins", "--no-scripts",
    "-d"..working_dir, "--working-dir="..working_dir,
    "--no-cache",
}

local function command(flags)
    local parser = clink.argmatcher():setendofflags():nofiles():_addexflags(common)
    if flags then
        flags.opteq = true
        parser:_addexflags(flags)
    end
    return parser
end

local commands = {
    ["about"] = command(),
    ["archive"] = command({
        "-f"..archive, "--format="..archive, "--dir="..dir, "--file="..file, "--ignore-filters",
    }):addarg({packages, fromhistory=true}),
    ["audit"] = command({
        "--no-dev", "-f"..audit, "--format="..audit, "--locked", "--abandoned="..abandoned,
        "--ignore-severity="..severity, "--ignore-unreachable", "-D", "--direct",
    }),
    ["browse"] = command({"-H", "--homepage", "-s", "--show"}):addarg({packages, fromhistory=true}):loop(1),
    ["bump"] = command({
        "-D", "--dev-only", "-R", "--no-dev-only", "--dry-run",
    }):addarg({packages, fromhistory=true}):loop(1),
    ["check-platform-reqs"] = command({"--no-dev", "--lock", "-f"..output, "--format="..output}),
    ["clear-cache"] = command({"--gc"}),
    ["completion"] = command({"--debug"}):addarg({"bash", "fish", "zsh"}),
    ["config"] = command({
        "-g", "--global", "-e", "--editor", "-a", "--auth", "--unset", "-l", "--list", "-f"..file,
        "--file="..file, "--absolute", "-j", "--json", "-m", "--merge", "--append", "--source",
    }):addarg({fromhistory=true}),
    ["create-project"] = command({
        "-s"..stability, "--stability="..stability, "--prefer-source", "--prefer-dist",
        "--prefer-install="..install, "--repository="..value, "--repository-url="..value, "--add-repository",
        "--require="..value, "--dev", "--no-dev", "--no-custom-installers", "--no-progress", "--no-secure-http",
        "--keep-vcs", "--remove-vcs", "--no-install", "--no-audit", "--audit-format="..audit,
        "--no-security-blocking", "--no-blocking", "--no-cooldown", "--ignore-platform-req="..value,
        "--ignore-platform-reqs", "--ask",
    }):addarg({fromhistory=true}):addarg(clink.dirmatches),
    ["depends"] = command({"-r", "--recursive", "-t", "--tree", "--locked"}):addarg({packages, fromhistory=true}),
    ["diagnose"] = command(),
    ["dump-autoload"] = command({
        "-o", "--optimize", "-a", "--classmap-authoritative", "--apcu", "--apcu-prefix="..value, "--dry-run",
        "--dev", "--no-dev", "--ignore-platform-req="..value, "--ignore-platform-reqs", "--strict-psr",
        "--strict-ambiguous",
    }),
    ["exec"] = command({"-l", "--list"}):addarg({fromhistory=true}),
    ["fund"] = command({"-f"..output, "--format="..output}),
    ["help"] = command({"--format="..format, "--raw"}),
    ["init"] = command({
        "--name="..value, "--description="..value, "--author="..value, "--type="..package_type,
        "--homepage="..value, "--require="..value, "--require-dev="..value, "-s"..stability,
        "--stability="..stability, "-l"..value, "--license="..value, "--repository="..value, "-a"..dir,
        "--autoload="..dir,
    }),
    ["install"] = command({
        "--prefer-source", "--prefer-dist", "--prefer-install="..install, "--dry-run", "--download-only",
        "--dev", "--no-suggest", "--no-dev", "--no-security-blocking", "--no-blocking", "--no-autoloader",
        "--no-progress", "--no-install", "--audit", "--audit-format="..audit, "-o", "--optimize-autoloader",
        "-a", "--classmap-authoritative", "--strict-psr-autoloader", "--apcu-autoloader",
        "--apcu-autoloader-prefix="..value, "--ignore-platform-req="..value, "--ignore-platform-reqs",
    }):addarg({packages, fromhistory=true}):loop(1),
    ["licenses"] = command({"-f"..licenses, "--format="..licenses, "--no-dev", "--locked"}),
    ["list"] = command({"--raw", "--format="..format, "--short"}),
    ["outdated"] = command({
        "-o", "--outdated", "-a", "--all", "--locked", "-D", "--direct", "--strict", "-M", "--major-only", "-m",
        "--minor-only", "-p", "--patch-only", "-A", "--sort-by-age", "--cooldown-period="..value, "-f"..output,
        "--format="..output, "--ignore="..value, "--no-dev", "--ignore-platform-req="..value,
        "--ignore-platform-reqs",
    }):addarg({packages, fromhistory=true}),
    ["policy"] = command({"-g", "--global", "-f"..file, "--file="..file}):addarg({"add-source"}),
    ["prohibits"] = command({"-r", "--recursive", "-t", "--tree", "--locked"}):addarg({packages, fromhistory=true}),
    ["reinstall"] = command({
        "--prefer-source", "--prefer-dist", "--prefer-install="..install, "--no-autoloader", "--no-progress",
        "-o", "--optimize-autoloader", "-a", "--classmap-authoritative", "--apcu-autoloader",
        "--apcu-autoloader-prefix="..value, "--ignore-platform-req="..value, "--ignore-platform-reqs",
        "--type="..package_type,
    }):addarg({packages, fromhistory=true}):loop(1),
    ["remove"] = command({
        "--dev", "--dry-run", "--no-progress", "--no-update", "--no-install", "--no-audit",
        "--audit-format="..audit, "--no-security-blocking", "--no-blocking", "--no-cooldown", "--update-no-dev",
        "-w", "--update-with-dependencies", "-W", "--update-with-all-dependencies", "--with-all-dependencies",
        "--no-update-with-dependencies", "-m", "--minimal-changes", "--unused", "--ignore-platform-req="..value,
        "--ignore-platform-reqs", "-o", "--optimize-autoloader", "-a", "--classmap-authoritative",
        "--apcu-autoloader", "--apcu-autoloader-prefix="..value,
    }):addarg({packages, fromhistory=true}):loop(1),
    ["repository"] = command({
        "-g", "--global", "-f"..file, "--file="..file, "--append", "--before="..value, "--after="..value,
    }):addarg({"list", "add", "remove", "set-url", "get-url", "enable", "disable"}),
    ["require"] = command({
        "--dev", "--dry-run", "--prefer-source", "--prefer-dist", "--prefer-install="..install, "--fixed",
        "--no-suggest", "--no-progress", "--no-update", "--no-install", "--no-audit", "--audit-format="..audit,
        "--no-security-blocking", "--no-blocking", "--no-cooldown", "--update-no-dev", "-w",
        "--update-with-dependencies", "-W", "--update-with-all-dependencies", "--with-dependencies",
        "--with-all-dependencies", "--ignore-platform-req="..value, "--ignore-platform-reqs", "--prefer-stable",
        "--prefer-lowest", "-m", "--minimal-changes", "--sort-packages", "-o", "--optimize-autoloader", "-a",
        "--classmap-authoritative", "--apcu-autoloader", "--apcu-autoloader-prefix="..value,
    }):addarg({packages, fromhistory=true}):loop(1),
    ["run-script"] = command({"--timeout="..value, "--dev", "--no-dev", "-l", "--list"}):addarg(scripts),
    ["search"] = command({
        "-N", "--only-name", "-O", "--only-vendor", "-t"..package_type, "--type="..package_type, "-f"..output,
        "--format="..output,
    }):addarg({fromhistory=true}):loop(1),
    ["self-update"] = command({
        "--1", "--2", "-r", "--rollback", "--clean-backups", "--no-progress", "--update-keys", "--stable",
        "--preview", "--snapshot", "--2.2", "--set-channel-only",
    }):addarg({fromhistory=true}),
    ["show"] = command({
        "--all", "--locked", "-i", "--installed", "-p", "--platform", "-a", "--available", "-s", "--self", "-N",
        "--name-only", "-P", "--path", "-t", "--tree", "-l", "--latest", "-o", "--outdated", "--ignore="..value,
        "-M", "--major-only", "-m", "--minor-only", "--patch-only", "-A", "--sort-by-age",
        "--cooldown-period="..value, "-D", "--direct", "--strict", "-f"..output, "--format="..output,
        "--no-dev", "--ignore-platform-req="..value, "--ignore-platform-reqs",
    }):addarg({packages, fromhistory=true}),
    ["status"] = command(),
    ["suggests"] = command({
        "--by-package", "--by-suggestion", "-a", "--all", "--list", "--no-dev",
    }):addarg({packages, fromhistory=true}):loop(1),
    ["update"] = command({
        "--with="..value, "--prefer-source", "--prefer-dist", "--prefer-install="..install, "--dry-run",
        "--dev", "--no-dev", "--lock", "--no-install", "--no-audit", "--audit-format="..audit,
        "--no-security-blocking", "--no-blocking", "--no-cooldown", "--no-autoloader", "--no-suggest",
        "--no-progress", "-w", "--with-dependencies", "-W", "--with-all-dependencies", "-o",
        "--optimize-autoloader", "-a", "--classmap-authoritative", "--strict-psr-autoloader",
        "--apcu-autoloader", "--apcu-autoloader-prefix="..value, "--ignore-platform-req="..value,
        "--ignore-platform-reqs", "--prefer-stable", "--prefer-lowest", "-m", "--minimal-changes",
        "--patch-only", "-i", "--interactive", "--root-reqs", "--bump-after-update="..value,
    }):addarg({packages, fromhistory=true}):loop(1),
    ["validate"] = command({
        "--no-check-all", "--check-lock", "--no-check-lock", "--no-check-publish", "--no-check-version", "-A",
        "--with-dependencies", "--strict",
    }):addarg(clink.filematches),
}

commands["home"] = commands["browse"]
commands["clearcache"] = commands["clear-cache"]
commands["cc"] = commands["clear-cache"]
commands["why"] = commands["depends"]
commands["dumpautoload"] = commands["dump-autoload"]
commands["i"] = commands["install"]
commands["why-not"] = commands["prohibits"]
commands["rm"] = commands["remove"]
commands["uninstall"] = commands["remove"]
commands["repo"] = commands["repository"]
commands["r"] = commands["require"]
commands["run"] = commands["run-script"]
commands["selfupdate"] = commands["self-update"]
commands["info"] = commands["show"]
commands["u"] = commands["update"]
commands["upgrade"] = commands["update"]

local names, links = {"global"}, {scripts}
for name, parser in pairs(commands) do
    table.insert(names, name)
    table.insert(links, name..parser)
end
commands.help:addarg(names)
local function on_command(_, word, _, _, user_data)
    if user_data and user_data.shared_user_data then
        user_data.shared_user_data.composer_global = word == "global"
    end
end

return clink.argmatcher("composer")
:_addexflags(common)
:setendofflags()
:addarg({onarg=on_command, "global"..command():addarg(links), links})
:nofiles()
