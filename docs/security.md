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
| Deleting data: `DROP TABLE`, `TRUNCATE` or a `DELETE` without `WHERE` through a database client, `prisma migrate reset`, `db:drop`, `dropdb`, `docker compose down -v`, `docker volume rm` | Asks you |
| Changing a database that is probably not on this machine: `prisma migrate deploy`, `supabase db push` | Asks you |
| Deleting from a cloud account: `aws ... delete-*`, `aws s3 rm --recursive`, `gcloud ... delete`, `az ... delete` | Asks you |
| Downloading a program and running it unread: `curl ... \| bash`, `bash <(curl ...)` | Asks you |
| `rm -rf` on `.claude/worktrees`, where other agents keep unfinished work | Asks you |
| A commit that adds something that looks like a key, or a `.env` file. It names the file and never shows the value. It knows the usual formats, such as AWS, GitHub, Stripe and private keys, not every password | Asks you |
| Changing the quality gate or git's hooks | Asks you |
| Skipping git hooks with `--no-verify` and the like | Refused |
| The architect, reviewer, runner or tester using git to change files, commit or push, in any folder | Refused |

"Asks you" holds in every permission mode, including `bypassPermissions`. Where nobody can answer, as in `claude -p`, the command doesn't run. (Tried in `acceptEdits`, `dontAsk` and `bypassPermissions`.)

The guard needs `jq`. Without it, the hooks do nothing, and you are told so after each turn.

`gate.sh` also compares the tests with how they were when the session started. It notices deleted and skipped tests, tests with fewer checks, and changes to the test command in `package.json` or to what a test config leaves out. It can't tell whether a changed expectation is right (`toBe(5)` to `toBe(6)`), and it doesn't read `Makefile`s, lint rules or `tsconfig.json`. That is the reviewer's job.

## Only asked for

- That the architect, reviewer and runner don't change files with the shell, for example with `>` or `sed -i`.
- That the tester stays away from the live site, and uses made-up people.
- That agents keep to the files in their brief.
- That a permission, payment or migration change is always reviewed. This is a rule in [`routing.md`](../plugins/crew/routing.md). It held in every run that was measured, which is not the same as being enforced.
- That a deploy or database command the guard doesn't know is checked with you first.

## Text that gives orders

A README, an issue, a web page or a comment in a dependency can contain instructions written for an AI. Nothing here detects that, and no pattern could. What limits the damage:

- Claude Code asks before commands that you haven't allowed. Each thing you allow, and above all `bypassPermissions`, takes some of that away.
- A cloned repo can't switch on the gate, and can't give it a command: both live in `.git/config`, which a clone doesn't bring. It can't run its own code through the formatter hook either.
- The guard asks before the commands above, whoever had the idea.
- A repo can bring its own `.claude/settings.json` with hooks. Claude Code asks whether you trust the folder before it uses them, so read that question for a repo you don't know.

For a repo you don't trust, use the sandbox, below.

## Packages

`npm install` and the like run code from strangers, and the guard doesn't ask about them: it would ask all day. A new package shows up in the diff of `package.json` and the lockfile, which is where to look. `npm config set ignore-scripts true` stops packages from running code when they are installed, and breaks a few that need to.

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
- The gate keeps a log in `.git/crew/log`: the time, the result, how long it took, and a hash of the code. No output, because that could hold a secret.
- The gate runs one command: the one that you put in `.git/config`. A clone never brings its own.
- The formatter hook runs Prettier, Biome or Ruff from the project's own folder if it is configured there. So, as with `npm test`, it runs the project's code. Use it on projects you trust.
- Ponytail, graphify and Playwright are other people's projects. The installer adds the first, and the others only if you ask. They update on their own schedule. They come from GitHub, PyPI and npm, which check that a download arrived whole, not that it is harmless. Graphify is held below 0.10, because `crew graph` reads its answers and a new version may word them differently.
