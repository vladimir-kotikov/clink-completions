require("arghelper")

local value = clink.argmatcher():addarg({fromhistory=true})
local secret = clink.argmatcher():addarg({})
local file = clink.argmatcher():addarg(clink.filematches)
local format = clink.argmatcher():addarg({"txt", "xml", "json", "md"})
local method = clink.argmatcher():addarg({"GET", "HEAD", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"})
local sort = clink.argmatcher():addarg({"domain", "method", "uri", "name", "action", "middleware", "definition"})
local section = clink.argmatcher():addarg({"environment", "cache", "drivers", "storage"})
local database = clink.argmatcher():addarg({"sqlite", "mysql", "mariadb", "pgsql", "sqlsrv", fromhistory=true})
local log_level = clink.argmatcher():addarg({
    "debug", "info", "notice", "warning", "error", "critical", "alert", "emergency",
})

-- Artisan Root can be called from a subdirectory. Stop at the nearest application.
local function models()
    local dir = os.getcwd()
    while not os.isfile(path.join(dir, "artisan")) do
        local parent, child = path.toparent(dir)
        if child == "" then return {} end
        dir = parent
    end

    local names = {}
    for _, name in ipairs(os.globfiles(path.join(dir, "app\\Models\\*.php"))) do
        local model = name:match("^([%w_]+)%.php$")
        if model then table.insert(names, model) end
    end
    return names
end

local model = clink.argmatcher():addarg({models, fromhistory=true})

local common = {
    opteq=true,
    "-h", "--help", "--silent", "-q", "--quiet", "-v", "-vv", "-vvv", "--verbose", "-V", "--version", "--ansi",
    "--no-ansi", "-n", "--no-interaction", "--env="..value,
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
    ["about"] = command({"--only="..section, "--json"}),
    ["clear-compiled"] = command(),
    ["completion"] = command({"--debug"}):addarg({"bash", "fish", "zsh"}),
    ["db"] = command({"--read", "--write", "--pooled"}):addarg({fromhistory=true}),
    ["dev"] = command({
        "-s", "--stream", "-t", "--tabs", "-i", "--inline", "--timestamps", "--no-restart", "--json",
        "--buffer-size="..value, "--stream-buffer-size="..value,
    }),
    ["docs"] = command():addarg({fromhistory=true}),
    ["down"] = command({
        "--redirect="..value, "--render="..value, "--retry="..value, "--refresh="..value, "--secret="..secret,
        "--with-secret", "--status="..value,
    }),
    ["env"] = command(),
    ["help"] = command({"--format="..format, "--raw"}),
    ["inspire"] = command(),
    ["list"] = command({"--raw", "--format="..format, "--short"}),
    ["migrate"] = command({
        "--database="..database, "--force", "--path="..file, "--realpath", "--schema-path="..file,
        "--schema-only", "--pretend", "--seed", "--seeder="..value, "--step", "--graceful",
        "--isolated="..value,
    }),
    ["optimize"] = command({"-e"..value, "--except="..value}),
    ["pail"] = command({
        "--filter="..value, "--message="..value, "--level="..log_level, "--auth="..value, "--user="..value,
        "--timeout="..value,
    }),
    ["reload"] = command({"-e"..value, "--except="..value}),
    ["serve"] = command({"--host="..value, "--port="..value, "--tries="..value, "--no-reload"}),
    ["test"] = command({
        "--without-tty", "--compact", "--coverage", "--min="..value, "--exactly="..value, "-p", "--parallel",
        "--profile", "--recreate-databases", "--drop-databases", "--without-databases", "--without-cache",
    }),
    ["tinker"] = command({"--execute="..value}):addarg(clink.filematches),
    ["up"] = command(),
    ["auth:clear-resets"] = command():addarg({fromhistory=true}),
    ["cache:clear"] = command({"--tags="..value, "--locks"}):addarg({fromhistory=true}),
    ["cache:forget"] = command():addarg({fromhistory=true}),
    ["cache:prune-stale-tags"] = command():addarg({fromhistory=true}),
    ["channel:list"] = command(),
    ["config:cache"] = command(),
    ["config:clear"] = command(),
    ["config:publish"] = command({"--all", "--force"}):addarg({fromhistory=true}),
    ["config:show"] = command():addarg({fromhistory=true}),
    ["db:monitor"] = command({"--databases="..value, "--max="..value}),
    ["db:seed"] = command({"--class="..value, "--database="..database, "--force"}):addarg({fromhistory=true}),
    ["db:show"] = command({"--database="..database, "--json", "--counts", "--views", "--types"}),
    ["db:table"] = command({"--database="..database, "--json"}):addarg({fromhistory=true}),
    ["db:wipe"] = command({"--database="..database, "--drop-views", "--drop-types", "--force"}),
    ["dev:list"] = command({"--json", "--filter="..value, "--except-vendor", "--only-vendor"}),
    ["env:decrypt"] = command({
        "--key="..secret, "--cipher="..value, "--force", "--path="..file, "--filename="..value,
    }),
    ["env:encrypt"] = command({"--key="..secret, "--cipher="..value, "--readable", "--prune", "--force"}),
    ["event:cache"] = command(),
    ["event:clear"] = command(),
    ["event:list"] = command({"--event="..value, "--json"}),
    ["install:api"] = command({"--composer="..value, "--force", "--passport", "--without-migration-prompt"}),
    ["install:broadcasting"] = command({
        "--composer="..value, "--force", "--without-reverb", "--reverb", "--pusher", "--ably", "--mercure",
        "--pretend", "--without-node",
    }),
    ["key:generate"] = command({"--show", "--force"}),
    ["lang:publish"] = command({"--existing", "--force"}),
    ["make:cache-table"] = command(),
    ["make:cast"] = command({"-f", "--force", "--inbound"}):addarg({fromhistory=true}),
    ["make:channel"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:class"] = command({"-i", "--invokable", "-f", "--force"}):addarg({fromhistory=true}),
    ["make:command"] = command({
        "-f", "--force", "--command="..value, "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:component"] = command({
        "--inline", "--view", "--path="..file, "-f", "--force", "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:config"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:controller"] = command({
        "--api", "--type="..value, "--force", "-i", "--invokable", "-m"..model, "--model="..model, "-p"..model,
        "--parent="..model, "-r", "--resource", "-R", "--requests", "-s", "--singleton", "--creatable",
        "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:enum"] = command({"-s", "--string", "-i", "--int", "-f", "--force"}):addarg({fromhistory=true}),
    ["make:event"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:exception"] = command({"-f", "--force", "--render", "--report"}):addarg({fromhistory=true}),
    ["make:factory"] = command({"-m"..model, "--model="..model}):addarg({fromhistory=true}),
    ["make:interface"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:job"] = command({
        "-f", "--force", "--sync", "--batched", "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:job-middleware"] = command({
        "-f", "--force", "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:listener"] = command({
        "-e"..value, "--event="..value, "-f", "--force", "--queued", "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:mail"] = command({
        "-f", "--force", "-m"..value, "--markdown="..value, "--view="..value, "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:middleware"] = command({"--test", "--pest", "--phpunit"}):addarg({fromhistory=true}),
    ["make:migration"] = command({
        "--create="..value, "--table="..value, "--path="..file, "--realpath", "--fullpath",
    }):addarg({fromhistory=true}),
    ["make:model"] = command({
        "-a", "--all", "-c", "--controller", "-f", "--factory", "--force", "-m", "--migration", "--morph-pivot",
        "--policy", "-s", "--seed", "-p", "--pivot", "-r", "--resource", "--api", "-R", "--requests", "--test",
        "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:notification"] = command({
        "-f", "--force", "-m"..value, "--markdown="..value, "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["make:notifications-table"] = command(),
    ["make:observer"] = command({"-f", "--force", "-m"..model, "--model="..model}):addarg({fromhistory=true}),
    ["make:policy"] = command({
        "-f", "--force", "-m"..model, "--model="..model, "-g"..value, "--guard="..value,
    }):addarg({fromhistory=true}),
    ["make:provider"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:queue-batches-table"] = command(),
    ["make:queue-failed-table"] = command(),
    ["make:queue-table"] = command(),
    ["make:request"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:resource"] = command({
        "-f", "--force", "-j", "--json-api", "-c", "--collection",
    }):addarg({fromhistory=true}),
    ["make:rule"] = command({"-f", "--force", "-i", "--implicit"}):addarg({fromhistory=true}),
    ["make:scope"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:seeder"] = command():addarg({fromhistory=true}),
    ["make:session-table"] = command(),
    ["make:test"] = command({"-f", "--force", "-u", "--unit", "--pest", "--phpunit"}):addarg({fromhistory=true}),
    ["make:trait"] = command({"-f", "--force"}):addarg({fromhistory=true}),
    ["make:view"] = command({
        "--extension="..value, "-f", "--force", "--test", "--pest", "--phpunit",
    }):addarg({fromhistory=true}),
    ["migrate:fresh"] = command({
        "--database="..database, "--drop-views", "--drop-types", "--force", "--path="..file, "--realpath",
        "--schema-path="..file, "--schema-only", "--seed", "--seeder="..value, "--step",
    }),
    ["migrate:install"] = command({"--database="..database}),
    ["migrate:refresh"] = command({
        "--database="..database, "--force", "--path="..file, "--realpath", "--seed", "--seeder="..value,
        "--step="..value,
    }),
    ["migrate:reset"] = command({"--database="..database, "--force", "--path="..file, "--realpath", "--pretend"}),
    ["migrate:rollback"] = command({
        "--database="..database, "--force", "--path="..file, "--realpath", "--pretend", "--step="..value,
        "--batch="..value,
    }),
    ["migrate:status"] = command({"--database="..database, "--pending="..value, "--path="..file, "--realpath"}),
    ["model:prune"] = command({
        "--model="..model, "--except="..value, "--path="..file, "--chunk="..value, "--pretend",
    }),
    ["model:show"] = command({"--database="..database, "--json"}):addarg(models),
    ["optimize:clear"] = command({"-e"..value, "--except="..value}),
    ["package:discover"] = command(),
    ["queue:clear"] = command({"--queue="..value, "--force"}):addarg({fromhistory=true}),
    ["queue:failed"] = command({"--queue="..value, "--json"}),
    ["queue:flush"] = command({"--hours="..value, "--queue="..value}),
    ["queue:forget"] = command():addarg({fromhistory=true}):loop(1),
    ["queue:listen"] = command({
        "--name="..value, "--delay="..value, "--backoff="..value, "--force", "--memory="..value,
        "--queue="..value, "--sleep="..value, "--rest="..value, "--timeout="..value, "--tries="..value,
    }):addarg({fromhistory=true}),
    ["queue:monitor"] = command({"--max="..value, "--json"}):addarg({fromhistory=true}),
    ["queue:pause"] = command({"--all"}):addarg({fromhistory=true}),
    ["queue:prune-batches"] = command({"--hours="..value, "--unfinished="..value, "--cancelled="..value}),
    ["queue:prune-failed"] = command({"--hours="..value}),
    ["queue:restart"] = command(),
    ["queue:resume"] = command({"--all"}):addarg({fromhistory=true}),
    ["queue:retry"] = command({"--queue="..value, "--range="..value}):addarg({fromhistory=true}):loop(1),
    ["queue:retry-batch"] = command({"--isolated="..value}):addarg({fromhistory=true}):loop(1),
    ["queue:work"] = command({
        "--name="..value, "--queue="..value, "--daemon", "--once", "--stop-when-empty",
        "--stop-when-empty-for="..value, "--delay="..value, "--backoff="..value, "--max-jobs="..value,
        "--max-time="..value, "--force", "--memory="..value, "--sleep="..value, "--rest="..value,
        "--timeout="..value, "--tries="..value, "--json",
    }):addarg({fromhistory=true}),
    ["route:cache"] = command(),
    ["route:clear"] = command(),
    ["route:list"] = command({
        "--json", "--method="..method, "--action="..value, "--name="..value, "--domain="..value,
        "--middleware="..value, "--path="..value, "--except-path="..value, "-r", "--reverse", "--sort="..sort,
        "--except-vendor", "--only-vendor",
    }),
    ["schedule:clear-cache"] = command(),
    ["schedule:interrupt"] = command(),
    ["schedule:list"] = command({"--timezone="..value, "--environment="..value, "--next", "--json"}),
    ["schedule:pause"] = command(),
    ["schedule:resume"] = command(),
    ["schedule:run"] = command({"--whisper"}),
    ["schedule:test"] = command({"--name="..value}),
    ["schedule:work"] = command({"--run-output-file="..file, "--whisper"}),
    ["schema:dump"] = command({"--database="..database, "--path="..file, "--prune", "--without-migration-data"}),
    ["session:garbage-collect"] = command(),
    ["storage:link"] = command({"--relative", "--force"}),
    ["storage:unlink"] = command(),
    ["stub:publish"] = command({"--existing", "--force"}),
    ["vendor:publish"] = command({"--existing", "--force", "--all", "--provider="..value, "--tag="..value}),
    ["view:cache"] = command(),
    ["view:clear"] = command(),
}

commands["cache:table"] = commands["make:cache-table"]
commands["config:make"] = commands["make:config"]
commands["notifications:table"] = commands["make:notifications-table"]
commands["queue:batches-table"] = commands["make:queue-batches-table"]
commands["queue:failed-table"] = commands["make:queue-failed-table"]
commands["queue:table"] = commands["make:queue-table"]
commands["session:table"] = commands["make:session-table"]
commands["queue:continue"] = commands["queue:resume"]
commands["schedule:continue"] = commands["schedule:resume"]

local names, links = {}, {}
local namespaces = {}
for name, parser in pairs(commands) do
    table.insert(names, name)
    table.insert(links, name..parser)
    local namespace = name:match("^([^:]+):")
    if namespace then namespaces[namespace] = true end
end
commands.help:addarg(names)

local groups = {}
for namespace in pairs(namespaces) do table.insert(groups, namespace) end
commands.list:addarg(groups)

return clink.argmatcher("artisan"):_addexflags(common):setendofflags():addarg(links):nofiles()
