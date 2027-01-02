---
name: onboard
description: Prepare a repository for agents. Finds and proves the test, lint and build commands, writes a short CLAUDE.md, and turns on the quality gate. Run once per repo.
disable-model-invocation: true
---

# Onboard this repository

Agents do poor work in a repo when they don't know how to check themselves. Fix that first.

1. **Find the commands.** Look at the package manifest, Makefile, CI config and README for install, run, test, lint, type check and build. Run each one. Only write down commands that you saw work, and tell the user about any that are broken.

2. **Write `CLAUDE.md`**, or improve the one that exists without dropping what the user wrote. Keep it under 60 lines. Include only what an agent could not learn by reading the code:
   - the proven commands, including how to run a single test
   - for an app: how to start it, its local address, and how to sign in with a test account. Name where the password is kept, and don't write it down here
   - conventions that differ from the norm, and any trap that costs people time
   - what must never be touched

   For every line, ask "would an agent get this wrong without it?" If not, cut it.

3. **Turn on the quality gate.** Pick a check that finishes in about a minute, usually type check, lint and unit tests. Show it to the user and explain that it will run by itself each time Claude finishes a turn that changed files. Once they agree, set it:

   ```bash
   git config crew.check "npm run typecheck && npm test"
   ```

   Look at the number of tests it reports, because a command that finds none often passes too. Two more settings are worth offering where they fit:

   ```bash
   git config crew.full "npm run check && npm run build && npm run test:integration"   # slower, for before a pull request: crew check --full
   git config --add crew.ignore "*.md"   # the gate doesn't look at these files at all, so only ones that can't break the check
   ```

   This is stored in `.git/config`, so it stays on this machine and applies to every worktree. `git config --unset crew.check` turns it off. On Windows, the gate runs it in Git Bash, so see it pass there and not only in PowerShell.

   Agents run the same check with `crew check`. Offer to add `Bash(crew check *)` to `permissions.allow` in `.claude/settings.json`, so that those in the background don't get stuck on a permission question. Add it only if the user agrees.

4. **Let tools enforce the style.** A rule that a linter checks beats one written in prose. If the repo has no linter or type check, offer to add the usual one for its language and include it in the gate. For TypeScript, `@cloudflare/oxlint-config` is a good strict default. Fix existing violations only if the user asks.

5. **Keep secrets and CI in order.** If there are files with secrets, such as `.env`, offer to add `Read(./.env)` and the like to `permissions.deny` in `.claude/settings.json`. See that CI runs the same command as the gate. If there is no CI, offer a workflow that does. Do either only if the user agrees.

6. **Get ready for parallel work.** Add `.claude/worktrees/` to `.gitignore`. If the app needs ignored files to run, such as `.env`, list them in `.worktreeinclude` so that each new worktree gets a copy. Don't list `node_modules` or build output.

7. **Let the customer tester work.** If this is a web app, offer to add `Bash(playwright-cli *)` to `permissions.allow` in `.claude/settings.json`. Explain that it lets `crew:tester` use a browser without asking each time. Add it only if the user agrees. If `playwright-cli` is missing, `~/.agent-setup/install.sh --browser` adds it (`install.ps1` on Windows).

8. **Check the code graph.** If the repo has more than about 300 files, run `crew graph hubs`. If graphify is missing, tell the user that `~/.agent-setup/install.sh --graphify` adds it, and what it is for: how far a change reaches, and circular imports.

Finish by telling the user which commands work, what the gate runs, and anything that is broken.
