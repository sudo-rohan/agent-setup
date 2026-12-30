# agent-setup

A Claude Code plugin (`plugins/crew`) and an installer for it. Bash and Markdown only.

- Test: `bash tests/run.sh` (a few seconds, starts no agents)
- Validate the plugin: `claude plugin validate ./plugins/crew --strict`
- Try a change without installing: `claude --plugin-dir ./plugins/crew`

Things that are easy to get wrong:

- Scripts must run on macOS's bash 3.2: no associative arrays, no `mapfile`, and an empty array needs `${a[@]+"${a[@]}"}`.
- Measure before you add instructions. Most skill text changes nothing (see docs/RESEARCH.md), so compare runs with and without it, and leave out what makes no difference.
- `routing.md` is added to every session, so each word costs tokens for every user. Keep it under a page.
- Plugin agents ignore `hooks`, `mcpServers` and `permissionMode` in their frontmatter.
- Don't clear a lock by its age. `find -mmin` deleted fresh ones on Linux, so the graph lock names the process that holds it.
- Never let a hook run a command that comes from a file in the repo. A cloned repo could then run code by itself. That is why the gate reads `git config`.
- Agents use model aliases (`opus`, `sonnet`, `haiku`), not full IDs, so they move to new versions by themselves.
