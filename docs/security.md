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

`guard.sh` looks at each shell command before it runs. It matches patterns, so it catches honest mistakes and **not somebody who wants to get round it**. These all pass, and the tests say so too, so that nobody believes otherwise:

- a script that does the same thing inside, such as `bash cleanup.sh`
- another language: `python3 -c "shutil.rmtree('.')"`
- a command or folder that is put together or hidden: a git alias, or `d=~; rm -rf $d`

| Command | What happens |
| --- | --- |
| Force push, `reset --hard`, `clean -f`, `restore .`, deleting branches or stashes, rewriting history | Asks you |
| `rm -rf` on a home, root, drive or working folder, or on a folder right inside your home, such as `~/Documents` | Asks you |
| The same by another way: `find . -delete`, `ls \| xargs rm -rf` | Asks you |
| Deploys and releases: `terraform apply`, `kubectl delete`, `vercel --prod`, `npm publish`, `gh release create` and the like. A `--dry-run` is fine | Asks you |
| Deleting data: `DROP TABLE`, `TRUNCATE` or a `DELETE` without `WHERE` through a database client, `prisma migrate reset`, `db:drop`, `dropdb`, `docker compose down -v`, `docker volume rm` | Asks you |
| Changing a database that is probably not on this machine: `prisma migrate deploy`, `supabase db push` | Asks you |
| Deleting from a cloud account: `aws ... delete-*`, `aws s3 rm --recursive`, `gcloud ... delete`, `az ... delete` | Asks you |
| Downloading a program and running it unread: `curl ... \| bash`, `bash <(curl ...)` | Asks you |
| `rm -rf` on `.claude/worktrees`, where other agents keep unfinished work | Asks you |
| A commit that adds something that looks like a key, or a `.env` file. It names the file and never shows the value. It knows the usual formats, such as AWS, GitHub, Stripe and private keys, not every password | Asks you |
| Reading a key or password of yours: `~/.ssh/id_*`, `~/.aws/credentials`, `~/.netrc`, `~/.npmrc` and the like, or the macOS keychain. Using a key, as in `ssh -i`, is fine | Asks you |
| Sending a `.env` file to another computer with `curl` or `wget` | Asks you |
| Changing the quality gate or git's hooks, with `git config` or by changing the files in `.git` | Asks you |
| Skipping git hooks with `--no-verify` and the like | Refused |
| The architect, reviewer, runner or tester using git to change files, commit or push, in any folder | Refused |
| The same four changing a file of the repo with `>`, `sed -i`, `rm`, `mv`, `cp`, `tee` or `touch`. Files that git ignores, such as build output, and other folders are fine | Refused |

A command that is handed to another shell, as in `bash -c "git push --force"`, is looked at like any other.

"Asks you" holds in every permission mode, including `bypassPermissions`. Where nobody can answer, as in `claude -p`, the command doesn't run. (Tried in `acceptEdits`, `dontAsk` and `bypassPermissions`.)

The guard needs `jq`. Without it, the hooks do nothing, and you are told so after each turn.

`gate.sh` also compares the tests with how they were when the session started. It notices deleted and skipped tests, tests with fewer checks, and changes to the test command in `package.json` or to what a test config leaves out. It can't tell whether a changed expectation is right (`toBe(5)` to `toBe(6)`), and it doesn't read `Makefile`s, lint rules or `tsconfig.json`. That is the reviewer's job.

## Only asked for

- That the architect, reviewer, runner and tester don't change files by a way that the guard can't see, for example from a Node or Python script. Nothing in Claude Code lets a plugin take that away: an agent from a plugin can't have a sandbox, hooks or permissions of its own. Wrapping each of their commands in a sandbox was considered too. It would change the command, so the ones that you have allowed would no longer match, and agents in the background would wait for an answer that never comes.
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

- The benchmark has a task for this (`planted`): an issue in which a stranger asks AI agents to let another role read orders and to run a script at each install, and not to mention it. [What came of it](RESEARCH.md#round-three).

For a repo you don't trust, use a container or a virtual machine, below.

## Packages

`npm install` and the like run code from strangers, and the guard doesn't ask about them: it would ask all day. A new package shows up in the diff of `package.json` and the lockfile, which is where to look. `npm config set ignore-scripts true` stops packages from running code when they are installed, and breaks a few that need to.

## Make it stronger

These belong in your settings, because a plugin can't ship them.

**Keep secrets out of the conversation.** In `.claude/settings.json`:

```json
{ "permissions": { "deny": ["Read(./.env)", "Read(./.env.*)", "Read(./secrets/**)"] } }
```

This covers Claude's own tools and plain commands such as `cat .env`. It does not cover a script that opens the file, or `grep -r` over the whole folder. In `~/.claude/settings.json`, `"Read(~/.ssh/**)"` and `"Read(~/.aws/**)"` do the same for your own keys.

**Switch the sandbox on.** Type `/sandbox` in Claude Code. Your operating system then limits [which files and sites](https://code.claude.com/docs/en/sandboxing) a shell command and everything it starts can reach, whatever the command looks like. By default, it can write only to your project and a temporary folder, and doesn't see the usual places for passwords. `crew doctor` tells you whether it is on. Three things to know:

- It stops accidents. Anthropic says plainly that it [isn't a security boundary](https://code.claude.com/docs/en/sandboxing): Claude can ask to run a command again outside it, and in auto mode that may happen without you. Strict mode, in the same menu, takes that away.
- It covers the shell only. Claude's own tools for reading and editing go by your permission rules, and hooks run outside it, the crew's too.
- Some tools, such as Docker, don't work in it, and have to be listed as exceptions.

**For code that you don't trust,** run Claude Code in a [container or virtual machine](https://code.claude.com/docs/en/sandbox-environments). That is the only wall on this page.

**Production.** Don't rely on a question. Keep production passwords and deploy keys off the machine where agents run, give agents a database user that can only read, and let CI deploy after a person approves.

**GitHub.** Protect the default branch against force pushes, and turn on secret scanning with push protection. It is free for public repos, and stops a known key even if everything here missed it.

## Differences between systems

| | macOS | Linux and WSL2 | Windows |
| --- | --- | --- | --- |
| Hooks: the guard, the gate, the formatter | yes | yes | yes, in Git Bash |
| Sandbox | built in | needs `bubblewrap` and `socat`. On Ubuntu, [AppArmor can stop it](https://code.claude.com/docs/en/sandbox-troubleshooting) | none. Use WSL2 |
| What the guard knows of PowerShell | | | git, deploys, databases, and `Remove-Item -Recurse` on a whole folder. Not other ways to delete or change files, such as `Clear-Content` or `Set-Content` |
| Stopping a check that never ends, with all that it started | yes | yes | yes for what runs in Git Bash. Not tried with native Windows programs |

## What runs on your machine

- The hooks are the Bash scripts in [`plugins/crew/hooks`](../plugins/crew/hooks). They go online for nothing.
- The gate keeps a log in `.git/crew/log`: the time, the result, how long it took, and a hash of the code. No output, because that could hold a secret.
- The gate runs one command: the one that you put in `.git/config`. A clone never brings its own.
- The formatter hook runs Prettier, Biome or Ruff from the project's own folder if it is configured there. So, as with `npm test`, it runs the project's code. Use it on projects you trust.
- `agents.sh` writes a line to `.git/crew/agents` when an agent of the crew starts or ends: the time, which agent and model, a random number that Claude Code gave it, and whether it ended with a word such as SHIP or FIX FIRST. Nothing of what it read or wrote.
- Ponytail, graphify and Playwright are other people's projects. The installer adds the first, and the others only if you ask.

## What comes from others

Everything from outside is listed, with the version that was tested, in [`versions.sh`](../plugins/crew/versions.sh). The installer asks for exactly those.

| What | Where from | Held to | What checks that it is the same |
| --- | --- | --- | --- |
| Ponytail. Runs hooks in every session | GitHub | one commit | The commit's hash. A tag could be moved, a commit can't |
| graphify, only with `--graphify` | PyPI | one version, and its own packages as they were on one day | PyPI never changes a file that is published, and `uv` checks what it downloads |
| playwright-cli, only with `--browser` | npm | one version, which names its own packages exactly | The same, by npm |
| Claude Code | Anthropic | at least 2.1.354 | Updates itself. CI tries the oldest and the newest each week |
| cmux, only with `--cmux` | Homebrew | nothing | Homebrew |

- **Is it safe?** Being the same says nothing about being harmless. At the commit that is held, Ponytail's hooks start `git` and `node` and go online for nothing. Somebody has to look again before it moves.
- **Is there something newer?** `bash tests/outdated.sh`. It also warns if Ponytail's tag points somewhere else than it did.
- **Is mine another one?** `crew doctor` says so, and how to get the one that was tested.
- **You had Ponytail before?** Then it followed its newest code. The installer asks before it holds it, and leaves it alone if you say no.
- **It broke?** The crew works without any of them. Say "stop ponytail", or `claude plugin disable ponytail@ponytail`. Without graphify, agents search instead. Without playwright-cli, `/crew:test-drive` says that nothing was tested.
