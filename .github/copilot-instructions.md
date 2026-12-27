# Contributing to clink-completions

Read the [repository layout](../README.md#repo-structure), [contribution guide](../README.md#development-and-contribution) and [CI checks](workflows/code-check.yml). Use a fresh branch from `master` per feature and describe the user-visible change in the commit.

## Designing a completion

- Start with the tool's help and similar matchers. Decide what should complete, what should remain untouched and when ordinary file completion should take over.
- Use an on-demand `clink.argmatcher` in `completions/` for a command. Link subcommands and reuse shared helpers in `modules/`. Root scripts load for everyone. Explain why the matcher API cannot handle a case before adding a global hook.
- Identify the risks in the new command and look for related patterns. Can a slow result outlive the input, as in [winget](../completions/winget.lua)? Could two programs share a name, as in [cf](../completions/cf.lua)? Check which assumptions apply before reusing code.
- Consider whether a query can run project code or contact a service. Check the cost per keystroke and when cached results expire. Give protocol flags readable names. Explain command-specific behavior and safety checks in the script. Keep background references in the PR.

## Passing input through `cmd.exe`

- Verify what each callback receives. `line_state:getword()` strips quotes during match generation but keeps them during `getwordbreakinfo()`. Compare with the raw line at the cursor. A trailing `^` can disappear from parsed words.
- If quoting assumes a native executable, verify its resolved path. The typed command can select a batch file with different parsing rules. Quote the executable and each argument separately, exclude redirections from arguments and skip the call if input cannot be passed safely.
- Preserve leading redirection such as `2>nul` where it prevents `cmd /c` from stripping outer quotes. Document why the launch and quoting rules work together.

## Verifying the change

- Run `test.bat` from the repository root (`luacheck .` and Busted with stock Lua 5.2). Busted mainly covers modules. Use `spec/` for applicable tests and mock programs with captured output. Avoid dependencies on installed tools or machine-specific paths.
- Test separately in a fresh Clink session. Compare results with the tool's documented behavior. Test what must not happen too. Check startup, unrelated commands and a missing executable.
- For suggestions, compare pasted and typed input, Tab and Right Arrow, and edits that change word boundaries. For project data, switch directories and try missing or malformed files.
- Trace launches before and after Tab, including synchronous and asynchronous suggestions. Try a same-name batch file earlier on PATH, quoted paths, trailing backslashes, `^`, `%` and `!`. Verify rejected input starts no process.

## Before asking for review

- Give the contributor reproducible checks so they can independently verify and take responsibility for every change. Report human and agent testing separately, including failures and gaps.
- For a suspected Clink bug, start with an issue describing the environment, minimal reproduction, expected and actual behavior. Keep hypotheses separate from observations.
- Respect review holds. Reply to each review point, including corrections on resolved threads, and link to the relevant change or evidence.
