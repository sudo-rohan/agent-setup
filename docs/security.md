# What is enforced, and what is only asked for

A sentence in a prompt is not a security control. This page says which protections hold by themselves, which ones catch mistakes, and which ones depend on the model doing as it was told.

## Enforced by Claude Code

| Protection | How |
| --- | --- |
| The scout can't change a file or run a command | Its `tools:` line has only Read, Grep and Glob |
| The architect, reviewer and runner can't use the editing tools | Their `tools:` line leaves them out. They do have a shell, see below |
| Agents can't start agents of their own | Only the implementer and tester could, and both are refused the Agent tool |
| Permission questions, modes and deny rules | Yours to set. A plugin can't change them, and this one doesn't try |

## Caught by the crew's hooks

`guard.sh` looks at each shell command before it runs. It matches patterns, so it catches honest mistakes and **not somebody who wants to get round it**: a script that does the same thing inside isn't seen.

| Command | What happens |
| --- | --- |
| Force push, `reset --hard`, `clean -f`, deleting branches or stashes, rewriting history | Asks you |
| `rm -rf` on a home, root, drive or working folder | Asks you |
| Deploys and releases: `terraform apply`, `kubectl delete`, `vercel --prod`, `npm publish`, `gh release create` and the like. A `--dry-run` is fine | Asks you |
| Deleting data: `DROP TABLE` or `TRUNCATE` through a database client, `prisma migrate reset`, `db:drop`, `dropdb` | Asks you |
| A commit that adds something that looks like a key, or a `.env` file. It names the file and never shows the value. It knows the usual formats, such as AWS, GitHub, Stripe and private keys, not every password | Asks you |
| Changing the quality gate or git's hooks | Asks you |
| Skipping git hooks with `--no-verify` and the like | Refused |
| The architect, reviewer, runner or tester using git to change files, commit or push, in any folder | Refused |

"Asks you" holds in every permission mode, including `bypassPermissions`. Where nobody can answer, as in `claude -p`, the command doesn't run. (Tried in `acceptEdits`, `dontAsk` and `bypassPermissions`.)

The guard needs `jq`. Without it, the hooks do nothing, and the session says so when it starts.

## Only asked for

- That the architect, reviewer and runner don't change files with the shell, for example with `>` or `sed -i`.
- That the tester stays away from the live site, and uses made-up people.
- That agents keep to the files in their brief.
- That a permission, payment or migration change is always reviewed. This is a rule in [`routing.md`](../plugins/crew/routing.md). It held in every run that was measured, which is not the same as being enforced.
- That a deploy or database command the guard doesn't know is checked with you first.

## Make it stronger

These belong in your settings, because a plugin can't ship them.

**Keep secrets out of the conversation.** In `.claude/settings.json`:

```json
{ "permissions": { "deny": ["Read(./.env)", "Read(./.env.*)", "Read(./secrets/**)"] } }
```

This covers Claude's own tools and plain commands such as `cat .env`. It does not cover a script that opens the file, or `grep -r` over the whole folder. Only the sandbox does.

**Put a real wall around the shell.** Claude Code's [sandbox](https://code.claude.com/docs/en/sandboxing) limits which files and sites a command and everything it starts can reach, whatever the command looks like. It works on macOS, Linux and WSL.

**Production.** Don't rely on a question. Keep production passwords and deploy keys off the machine where agents run, give agents a database user that can only read, and let CI deploy after a person approves.

**GitHub.** Protect the default branch against force pushes, and turn on secret scanning with push protection. It is free for public repos, and stops a known key even if everything here missed it.

## What runs on your machine

- The hooks are the Bash scripts in [`plugins/crew/hooks`](../plugins/crew/hooks). They go online for nothing.
- The gate runs one command: the one that you put in `.git/config`. A clone never brings its own.
- The formatter hook runs Prettier, Biome or Ruff from the project's own folder if it is configured there. So, as with `npm test`, it runs the project's code. Use it on projects you trust.
- Ponytail, graphify and Playwright are other people's projects. The installer adds the first, and the others only if you ask. They update on their own schedule.
