# Contributing to clink-completions

Read the [contribution guide](../README.md#development-and-contribution) and start each feature on a fresh branch from `master`. Keep the diff focused on the requested command.

## Adding a command

- Put the script in `completions/` and use `clink.argmatcher`. Root scripts load at startup for everyone. Explain why an argmatcher cannot handle the task before adding a global generator.
- For matches supplied by a tool, see [winget.lua](../completions/winget.lua) and [cf.lua](../completions/cf.lua). Keep command-specific logic in the script and reserve `modules/` for shared helpers.
- Give protocol flags meaningful names. Keep comments about behavior and safety self-contained. Put supporting references and version history in the PR discussion unless the code depends on them.

## Calling a program through `cmd.exe`

- Use the resolved path and check that it names the intended native `.exe`. Running the first word as typed can select a batch file with different quoting rules.
- For a native `.exe`, quote each argument separately. Preserve leading redirection such as `2>nul` when it prevents `cmd /c` from stripping outer quotes. Explain why the quoting works.
- Check what each callback receives. Parsed words can lose quotes or a trailing caret. If the original input cannot be passed safely, skip the call.

## Before submitting

- Run `test.bat` from the repository root or run the [CI checks](workflows/code-check.yml) with stock Lua 5.2. Keep Busted tests in `spec/` independent of installed tools and paths. Use captured output to mock external programs.
- Test separately in Clink. Verify the matcher stays inactive at startup, for unrelated commands and when the executable is absent. Check the first Tab and file completion where applicable.
- If the matcher runs a tool, trace what Tab launches. Test a same-name batch file earlier on PATH, quoted paths, trailing backslashes, `^`, `%` and `!`. Verify unsafe input starts no process.
- Report the repository checks and interactive results separately. Identify anything untested and answer outstanding review comments.
