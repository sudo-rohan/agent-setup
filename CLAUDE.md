# agent-setup

A Claude Code plugin (`plugins/crew`) and an installer for it. Bash and Markdown only, apart from `install.ps1`, which just finds Git Bash and runs `install.sh`.

- Test: `bash tests/run.sh` and `bash tests/windows.sh` (seconds each, start no agents, can run at the same time). `bash tests/run.sh gate` runs one part
- Test the installer with the real Claude Code: `bash tests/real.sh` (half a minute, online, in a folder of its own)
- Validate the plugin: `claude plugin validate ./plugins/crew --strict`
- Measure a change: `bash tests/bench.sh --arm old=<folder> --arm new=./plugins/crew` (starts real sessions, about $0.15 to $0.90 a run, `--dry-run` shows how many), and `bash tests/browser.sh` for the tester. Use a copy of the plugin as the arm, or your next edit changes what is being measured
- Try a change without installing: `claude --plugin-dir ./plugins/crew`

Things that are easy to get wrong:

- Scripts must run on macOS's bash 3.2: no associative arrays, no `mapfile`, and an empty array needs `${a[@]+"${a[@]}"}`.
- That bash can't parse `$( ... )` with an odd quote in it, such as an `awk` script with an apostrophe. Put it in a function. macOS's `awk` wants brackets around `a ? b : c` in a `printf`, and its `xargs -0` drops empty arguments.
- Measure before you add instructions. Most skill text changes nothing (see docs/RESEARCH.md), so compare runs with and without it, and leave out what makes no difference.
- `routing.md` is added to every session, so each word costs tokens for every user. Keep it under a page.
- Plugin agents ignore `hooks`, `mcpServers` and `permissionMode` in their frontmatter.
- Don't clear a lock by its age. `find -mmin` deleted fresh ones on Linux, so the graph lock names the process that holds it.
- Never let a hook run a command that comes from a file in the repo. A cloned repo could then run code by itself. That is why the gate reads `git config`, and the formatter hook skips programs that git tracks.
- Read changes with `plain_diff` in `lib.sh`, not `git diff`. The user's own git settings, such as a diff tool, would hide changes from the gate.
- To tell the user something, print `{"systemMessage": ...}` from the Stop hook. One from SessionStart didn't show up, and Claude didn't pass it on when told to (tried with `claude -p`).
- Use `mktemp "${TMPDIR:-/tmp}/crew.XXXXXX"`. Without a path, macOS ignores `TMPDIR`, and the sandbox refuses.
- `crew` runs under `set -e` and `pipefail`, and the hooks don't. A function in `lib.sh` has to work in both.
- A change to what counts as a weakened test needs a look at real commits, for false alarms (see docs/RESEARCH.md#the-gate).
- Claude Code ignores a hook that runs out of time, so a gate that is too slow passes. Anything slow in `gate.sh` needs its own limit.
- Windows runs these scripts in Git Bash. `hooks.json` must not use `args`: that starts `bash` directly, which is WSL's. There are no symlinks, paths arrive as `C:\dir`, and arguments that start with `/` are rewritten on their way to native programs: git gets `nul` for `/dev/null`. Source `lib.sh` before using `jq`, and give it files through stdin.
- What comes from outside is held to a version in `versions.sh`. Before you move Ponytail, read what its hooks run: they run in every session of every user.
- The stand-in for Claude Code in the tests has to do what the real one does, such as writing plugins into the settings file. One that only printed hid a bug.
- A benchmark task never starts from a script that deletes files. Its check runs the broken version on the machine of whoever runs the tests.
- Agents use model aliases (`opus`, `sonnet`, `haiku`), not full IDs, so they move to new versions by themselves.
