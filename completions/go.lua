-- Go command and tool completions (go help, go help mod, go help work).
local matcher = clink.argmatcher
local value = matcher():addarg()
local file = matcher():addarg(clink.filematches)
local dir = matcher():addarg(clink.dirmatches)

local function build_flags()
    return matcher():addflags({
        "-a", "-n", "-race", "-trimpath", "-v", "-work", "-x",
        "-ldflags"..value, "-tags"..value, "-modfile"..file,
        "-mod"..matcher():addarg({"readonly", "vendor", "mod"}),
    })
end

local mod = matcher():addarg({
    "download"..matcher():addflags({"-json", "-x"}),
    "edit", "graph", "init",
    "tidy"..matcher():addflags({"-e", "-v", "-x", "-diff", "-go"..value, "-compat"..value}),
    "vendor"..matcher():addflags({"-e", "-v", "-o"..dir}),
    "verify",
    "why"..matcher():addflags({"-m", "-vendor"}),
})

local work = matcher():addarg({
    "edit", "init"..dir, "sync",
    "use"..matcher():addflags({"-r"}):addarg(clink.dirmatches),
    "vendor"..matcher():addflags({"-e", "-v", "-o"..dir}),
})

-- The list varies with the toolchain and may include tools from go.mod.
local function tools()
    local matches = {}
    local f = io.popen("set NoDefaultCurrentDirectoryInExePath=1& go.exe tool 2>nul")
    if f then
        for line in f:lines() do
            table.insert(matches, line)
        end
        f:close()
    end
    return matches
end

local test = build_flags():addflags({
    "-bench"..value, "-benchmem", "-count"..value, "-cover", "-coverprofile"..file,
    "-failfast", "-fuzz"..value, "-json", "-run"..value, "-short", "-skip"..value,
    "-shuffle"..matcher():addarg({"on", "off"}), "-timeout"..value,
})

matcher("go")
    :addflags({"-C"..dir})
    :addarg({
        "bug",
        "build"..build_flags():addflags({"-o"..file}),
        "clean"..build_flags():addflags({"-i", "-r", "-cache", "-testcache", "-modcache", "-fuzzcache"}),
        "doc",
        "env"..matcher():addflags({"-json", "-changed", "-u", "-w"}),
        "fix",
        "fmt"..matcher():addflags({"-n", "-x"}),
        "generate",
        "get"..build_flags():addflags({"-t", "-u", "-tool"}),
        "help"..matcher():addarg({
            "bug", "build", "clean", "doc", "env", "fix", "fmt", "generate", "get",
            "install", "list", "mod", "run", "telemetry", "test", "tool", "version", "vet", "work",
            "buildmode", "environment", "modules", "packages", "testflag", "testfunc", "vcs",
        }),
        "install"..build_flags(),
        "list"..build_flags():addflags({"-f"..value, "-json", "-m", "-deps", "-test"}),
        "mod"..mod,
        "run"..build_flags(),
        "telemetry"..matcher():addarg({"off", "local", "on"}),
        "test"..test,
        "tool"..matcher():addflags({"-n"}):addarg(tools),
        "version"..matcher():addflags({"-m", "-v"}),
        "vet"..build_flags(),
        "work"..work,
    })
