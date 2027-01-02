# agent-setup

One command turns Claude Code into a small engineering team: Opus thinks and drives, Sonnet writes the code, Haiku does the legwork. It comes with skills for building and shipping, checks that run by themselves, and a way to run several agents at once.

## Set it up

**macOS and Linux**

```bash
gh repo clone sudo-rohan/agent-setup ~/.agent-setup && ~/.agent-setup/install.sh --cmux --graphify --browser
```

**Windows**, in PowerShell ([more about Windows](#windows))

```powershell
git clone https://github.com/sudo-rohan/agent-setup "$HOME\.agent-setup"
powershell -ExecutionPolicy Bypass -File "$HOME\.agent-setup\install.ps1" --graphify --browser
```

Each option can be left out:

- `--cmux` adds the [cmux](https://cmux.com) terminal for running several agents
- `--graphify` adds [a map of large codebases](#the-code-graph)
- `--browser` lets [the customer tester](#the-customer-tester) use your app. It needs Node.js

If Claude Code is missing, the installer offers to install it. If it is too old for the newest models, the installer updates it. You need `git`, `jq`, [`gh`](https://cli.github.com) and Node.js.

Then, in each project:

```bash
claude            # new sessions have the crew
/crew:onboard     # once per repo: finds the test commands and turns on the quality gate
```

| | |
| --- | --- |
| Update | `git -C ~/.agent-setup pull`. New sessions use it at once |
| Go back | `git -C ~/.agent-setup log --oneline`, then `git -C ~/.agent-setup switch --detach <commit>`. `git -C ~/.agent-setup switch main` returns to the latest |
| Update the rest | Run the installer again. It brings Ponytail to the version that goes with this one |
| Look first | `~/.agent-setup/install.sh --dry-run`, with your other options. Changes nothing |
| Check | `crew doctor` |
| Remove | `~/.agent-setup/install.sh --uninstall`. It checks that everything is gone, and says what isn't |

On Windows, write `$HOME\.agent-setup` for `~/.agent-setup`, and run `install.ps1` the way you did to install.

The installer adds two plugins (this one and [Ponytail](#ponytail)), the `crew` command, and one line in your settings that tells Ponytail which agents to leave alone. It doesn't touch your `CLAUDE.md` or your other settings. Before its first change, it keeps a copy of the file in `settings.json.before-crew`.

If an extra can't be installed, the rest still is, and a list at the end says what is missing. Running the installer again is always safe, also after it was interrupted. What it downloads is held to [versions that were tested](docs/security.md#what-comes-from-others).

## Who does what

The session you type into is the **driver**. It owns the goal, splits up the work, hands it out and checks what comes back.

| Role | Model | Effort | What it does | Can edit? |
| --- | --- | --- | --- | --- |
| **driver** (your session) | Opus | medium | Plans, delegates, checks, makes small edits | yes |
| `crew:architect` | Opus | high | Hard design choices, bugs that survived two fixes | no |
| `crew:implementer` | Sonnet | medium | Writes code and tests from a brief | yes |
| `crew:reviewer` | Opus | high | Reviews the diff with fresh eyes: bugs first, then code quality | no |
| `crew:tester` | Haiku, two at a time | medium | Uses your app in a browser like a customer | no |
| `crew:scout` | Haiku | medium | Opens files, finds things, traces usages | no |
| `crew:runner` | Haiku | low | Runs tests and builds, reports only the failures | no |

You don't need to name them. The driver picks. You can also ask directly: "use crew:scout to find where sessions expire".

"Can edit: no" is enforced for the scout, which has no tool that could change a file. The others need a shell for running commands. They are refused git commands that change files, such as `git stash`, and shell commands that do, such as `sed -i` or `>`, because another agent may be editing the same folder. That catches mistakes. Beyond that it is an instruction. [docs/security.md](docs/security.md) lists what is enforced and what is only asked for.

### How careful it is

The driver picks a mode by what a mistake would cost, not by how many lines change, and says which one and why:

| Mode | For | What happens |
| --- | --- | --- |
| **Fast** | Small and easy to undo | One agent, makes the edit, runs the check |
| **Standard** | New behaviour, or several files | A short plan and tests. A review if a mistake would be hard to see |
| **Deep** | Sign-in, permissions, payments, personal data, migrations, deleting data, concurrency. Even one line | Reads every caller, always ends with `crew:reviewer`, asks before a step that can't be undone |

To choose it yourself, say so: "use fast mode", or "do this in deep mode".

What that means for common kinds of work:

| Work | Mode | Who does it |
| --- | --- | --- |
| Typo, text, a small bug with a clear cause | Fast | The driver, alone |
| Small feature | Standard | The driver, alone if each step depends on the last. Otherwise `crew:implementer` |
| Large feature | Standard, or deep by what it touches | `/crew:spec`, then `/crew:build` with implementers side by side where they share no files |
| Refactoring | Standard | The driver. Implementers, if it splits into parts that share no files |
| Architecture | By what it touches | `crew:architect` decides, and the driver carries it out |
| Security, money, personal data, migrations | Deep | The driver, and always `crew:reviewer` |
| A bug that nobody understands | | `/crew:debug`, then `crew:architect` after two failed fixes |
| Finding things out | | `crew:scout`, several at once for separate questions |

Deep mode costs more: about $0.50 instead of $0.34 for a small change to who may read an order. In our test that change was reviewed every time, against 2 times in 5 before. The code was right either way, so think of it as insurance. [The numbers](docs/RESEARCH.md#modes).

### Why Opus drives

Fable is the stronger model, so it looks like the obvious driver. Anthropic measured both with the same Sonnet workers on a job too big for one context window:

| Driver + workers | Score (F1) | Cost per run |
| --- | --- | --- |
| **Opus + Sonnet** | **0.831** | **$139** |
| Fable 5.2 + Sonnet | 0.833 | $165 |
| Opus alone | 0.827 | $200 |
| Opus + Haiku | 0.677 | $47 |

The first two scores are the same within the margin of error, and Fable costs 19% more. The last row is why Haiku finds and runs things here but never writes the code. (Measured with Opus 5.5, Sonnet 5.5 and Haiku 5.5. Anthropic has not published this test for 5.6, which has the same prices.)

### When the driver works alone

Splitting work is not free. In the same research, one strong model beat a team whenever the work was a single chain of steps that fits in one context. So the driver makes small or tightly connected edits itself, and hands Sonnet anything it can describe in a brief.

If you want Sonnet to write *all* the code, delete the paragraph that starts "Make the edit yourself" in [`routing.md`](plugins/crew/routing.md).

If something fails, the work moves up: Sonnet retries at high effort, then the driver takes over. If the architect is wrong twice, it runs once more at extra-high effort. After that, Claude stops and tells you what was tried.

Sources and the full reasoning are in [docs/RESEARCH.md](docs/RESEARCH.md).

### Always the latest models

The agents ask for `opus`, `sonnet` and `haiku` by name, not by version. Today that means Opus 5.6, Sonnet 5.6 and Haiku 5.5, and newer versions when they come out. Claude Code decides what the names mean, so an old copy gives you old models. The installer updates anything older than 2.1.354, and `crew doctor` tells you if yours falls behind.

### Ponytail

[Ponytail](https://github.com/DietrichGebert/ponytail) makes Claude write the smallest code that fully does the job: reuse what is there, then the standard library, then an installed package, and only then something new. The setup installs it for you.

It applies to your session and to the agents that plan, write and review. The scout, runner and tester don't get it, because they don't write code, and a tester shouldn't look for shortcuts. In our test on Sonnet 5.6, the code came out 26% shorter, 20% faster and 13% cheaper, and all of it was still correct.

Say "stop ponytail" to switch it off for a session, or `/ponytail lite` for a gentler version. It is somebody else's project and runs hooks of its own in every session, so the installer holds it to one version that was read and tested. Run the installer again after an update of this repo to get the next one.

## Skills

| Skill | What it does | Who starts it |
| --- | --- | --- |
| `/crew:onboard` | Finds the commands that work, writes a short `CLAUDE.md`, turns on the gate | you |
| `/crew:spec` | Turns a rough idea into a one-page spec, then has a fresh agent read it cold to find the gaps | you or Claude |
| `/crew:build` | Scout, plan, write, test, try it in a browser, review | you or Claude |
| `/crew:test-drive` | Runs your app, sends testers through it like customers, fixes what breaks | you or Claude |
| `/crew:tdd` | Writes the test cases before the code | you or Claude |
| `/crew:debug` | Finds the cause before changing code | you or Claude |
| `/crew:parallel` | Splits work so that agents don't collide | you or Claude |
| `/crew:ship` | Checks, reviews, commits, opens the PR. Never merges | you |

A normal feature goes `/crew:spec` → `/clear` → `/crew:build SPEC.md` → `/crew:ship`.

Claude Code already has `/code-review`, `/simplify`, `/batch` and `/security-review`, so this doesn't copy them. For a big change, `/simplify` before `/crew:ship` is worth it: four agents look for cleanups and make them.

## Run many agents at once

Each agent gets its own git worktree, so they can't overwrite each other.

```bash
crew run login-bug "Fix the redirect loop after login. Check with: npm test"
crew run dark-mode "Add a dark mode toggle to settings" --plan

crew fan tasks.txt     # one agent per line, each line "name: task"
crew ls                # see them all, open one, answer it, stop it
```

`crew` picks the best place to open them:

- **In [cmux](https://cmux.com)** (macOS): each agent gets its own tab, which lights up when it needs you. This is the best way to watch several.
- **In tmux**: each agent gets its own window.
- **Anywhere else**: they run in the background, and `crew ls` lists them.

`crew team` starts one session whose agents talk to each other, using Claude Code's experimental agent teams. Anthropic puts these at about 7 times the tokens of a normal session when teammates run in plan mode, so save it for problems that need a debate.

Good to know:

- Opus 5.6 and Sonnet 5.6 need Claude Code 2.1.354 or later. Older versions use 5.5. `crew doctor` tells you.
- Run `claude` once in a repo and accept the trust prompt before you use `crew` there.
- Claude Code removes worktrees that hold no work, and keeps those that do. To remove one yourself, use `git worktree remove`, which refuses if something isn't committed.
- If one agent can't start, say because of a usage limit, `fan` starts the others and names the ones that are missing.
- After a crash or a restart, `crew doctor` lists worktrees that hold work which isn't committed. Nothing here ever deletes one. `claude --continue` picks a session up again, and the gate then checks what it left.
- Every agent is a full session on your quota. `fan` stops at 5 unless you raise `--max`. Three to five is about what one person can review.
- If your app needs ignored files such as `.env`, list them in `.worktreeinclude`. Each worktree gets a copy.

## The customer tester

Tests check what the author thought of. Customers do everything else: they double-click Pay, change their mind, press Enter in the wrong box and use a small phone.

```
/crew:test-drive                       test the current change
/crew:test-drive the checkout page     test something in particular
```

`/crew:build` and `/crew:ship` do this by themselves when a change is something people can see or click.

**How it works**

1. Claude reads the change and lists every button, field and message it affects.
2. It starts your app on your machine and sends `crew:tester`, which opens a real browser. The tester isn't told how the code works or what Claude suspects.
3. The tester makes six passes over every control on the list:

   | Pass | What it does |
   | --- | --- |
   | Straight through | The main job from start to finish, checking every number and message |
   | Everything twice | Double-clicks, repeats, and looks for duplicates |
   | Changing your mind | Goes below one, removes things, undoes, goes back, refreshes |
   | Careless typing | Extra spaces, O'Brien, Zoë, very long text, nothing at all, Enter in every box |
   | On a phone | The whole job again on a small screen, looking at each picture |
   | Things go wrong | Only a keyboard, no connection, signed out in another tab, two tabs after the same last item, and the width of a tablet |

4. Claude confirms each bug, writes a test that fails because of it, fixes it, and sends a new tester to check.

**How well does it work?** Measured on two small demo apps with bugs planted in them. The second app was never used while writing the tester:

| Tester | First app (12 bugs) | Second app (10 bugs) | Cost per run |
| --- | --- | --- | --- |
| "Test this app and report bugs", Sonnet | 5, 6 | 2, 3 | about $0.13 |
| **`crew:tester`, Haiku** | 10, 10, 11 | 5, 7, 7, 8, 9 | about $0.10 |
| `crew:tester`, Opus | 12 | 10, 10 | about $1.65 |

These were measured with the first five passes. The sixth was added later and measured on a third app, which is in this repo:

| Haiku, 4 runs each | Bugs found, of 15 | Cost per run |
| --- | --- | --- |
| Five passes | 9, 11, 9, 8 | $0.15 |
| **Six passes** | 14, 13, 15, 15 | $0.37 |

Haiku beats Sonnet here because it follows the passes to the letter, while Sonnet hurries. While you build, Claude sends two Haiku testers together, which found 8.6 of 10 on average in the second app. For the last check before shipping, and for payments, sign-in or personal data, it sends Opus.

Testers work in the background, where nobody can answer a permission question. So allow the browser tool once per project: `/crew:onboard` offers to add `Bash(playwright-cli *)` to your permissions.

It can't promise that there are no bugs. It finds what breaks when the app is used in these ways. It only runs against a copy on your machine or a staging site, never the live one.

## Coding practices

These were chosen by research and testing, not by reputation. [docs/RESEARCH.md](docs/RESEARCH.md#coding-practices) has the evidence, and what was left out.

| Practice | What it means | Where it happens |
| --- | --- | --- |
| **Test cases first** | Turn the requirement into a full list of test cases, then write the code. This is a simple form of test-driven development (TDD) | `crew:implementer`, `/crew:tdd` |
| **Agree on "done" first** | Every task starts with a check that proves it works | `/crew:spec`, `/crew:build` |
| **Never switch off a test** | If tests were deleted, skipped or left with fewer checks, Claude is stopped and must explain | the quality gate |
| **Someone else checks** | The agent that wrote the code never approves it | `crew:reviewer`, `crew:tester` |
| **Every bug leaves a test** | A test that fails because of the bug comes before the fix | `/crew:debug`, `/crew:test-drive` |
| **Find the cause first** | No code changes until the failure is explained | `/crew:debug` |
| **Small changes** | One idea per pull request | `/crew:ship` |
| **Follow the project's standards** | New code keeps to the rules in `CLAUDE.md` and looks like the code around it. Each finding has to name the rule or the example, so it isn't a matter of taste | `crew:reviewer` |
| **Let tools enforce style** | A linter and type checker, not reminders | `/crew:onboard` |

## The code graph

Text search finds a name. It is bad at questions about the shape of the whole codebase, such as "what breaks if I change this file?" [Graphify](https://github.com/Graphify-Labs/graphify) reads your code once and records what imports and calls what. `crew graph` asks that map:

```bash
crew graph affected src/auth/session.ts --depth 3   # every file that imports it, grouped by distance
crew graph cycles                                   # circular imports
crew graph hubs                                     # the most connected code: where to start reading
crew graph chain loginHandler createSession         # how one function reaches another
```

You don't have to run these. When graphify is installed and the repo has 300 files or more, each session is told about `crew graph`, and the driver, architect and reviewer use it when a question fits.

**How it works**

1. The first question builds the map, which took about 5 seconds for 1,800 code files. It uses a parser and no AI model, so it costs no tokens and your code stays on your machine.
2. After that, files that changed are read again before each answer, which takes about 2 seconds. If nothing changed, it answers straight away.
3. The map lives inside `.git`, so there is nothing to commit or ignore, and every worktree gets its own.

**Does it help?** Only for some questions, so that is how it is wired. Measured on one TypeScript repo with 1,800 code files:

| Question | Without the graph | With it |
| --- | --- | --- |
| What depends on this file, three levels out? (Opus, 3 runs each) | 49 s, $0.25 | **17 s, $0.11**, same correct answer |
| Which files import each other in a circle? (Haiku) | 53 to 71 s, 1 full answer in 6 | **8 s, 3 out of 3 correct** |
| Who calls this function? (Haiku) | **correct** | also correct, but about 40% more tokens |

That is why the scout still uses plain search. The graph also misses function calls made in tests, so agents are told never to conclude from it that something is unused or untested.

**What about `/graphify`?** That is graphify's own skill. It also reads documents, PDFs and images, using a model, and draws the result as a web page. It is good for exploring a mix of code and papers. For everyday coding it is heavy, because its instructions alone are about 13,000 tokens. Run `graphify install` if you want it. The two don't affect each other.

## Checks that run by themselves

| When | What happens |
| --- | --- |
| Claude finishes a turn that changed files | Runs your repo's check. If it fails, Claude goes back and fixes it, up to 3 times. If Claude has no new fix, it stops sooner and you are told |
| The check passes, but it checks less than before: tests were deleted, skipped or lost some of their checks, or the test command changed | Claude is stopped once, and has to undo it or tell you why |
| The check passes on code that it failed on before | You are told that it is flaky, or that something outside the code changed |
| The check doesn't finish | It is stopped, Claude is told to find out why, and if it happens again you are told that the code has not been checked |
| A long conversation is compacted | Claude is told what the summary must keep: your rules, decisions, failed attempts, and results that were only seen in command output |
| Claude edits a file | Formats it with the formatter your project already uses (Prettier, Biome, Ruff, gofmt, rustfmt) |
| Claude is about to force push, throw away uncommitted or stashed work, delete a branch that may not be merged, or `rm -rf` a whole folder | Asks you first |
| Claude is about to read a key or password of yours, such as `~/.ssh/id_rsa`, or to upload a `.env` file | Asks you first |
| Claude is about to deploy, publish a package or release, or delete data from a database or a cloud account | Asks you first |
| Claude is about to download a program and run it unread, as in `curl ... \| bash` | Asks you first |
| Claude is about to commit something that looks like a key, or a `.env` file | Asks you first, and names the file |
| Claude is about to change the quality gate or git's hooks | Asks you first |
| Claude tries to skip git hooks, with `--no-verify`, `git commit -n` and the like | Refused, and told to fix the problem |

The first one is the **quality gate**, and it does the most for quality. It is off until you give it a command, which `/crew:onboard` does for you:

```bash
git config crew.check "npm run typecheck && npm test"
```

Keep it to about a minute. It is stopped after 9.5 minutes, or sooner if you set `git config crew.timeout 120` (in seconds). `git config --unset crew.check` turns it off. It lives in `.git/config` on purpose: that file isn't part of a clone, so nobody else's repo can use it to run commands on your machine.

Two more settings, if they fit your repo:

```bash
git config crew.full "npm run check && npm run build && npm run test:integration"
git config --add crew.ignore "*.md"
```

- **`crew.full`** is for what is too slow to run after every turn: integration tests, a build, a security scan. `/crew:ship` runs it before a pull request, and you can with `crew check --full`.
- **`crew.ignore`** names files that can't break the check, so that changing only those doesn't run it. Nothing is ignored unless you say so.

**`crew check`** runs the same command by hand, and remembers which versions of the code passed. Agents use it too, so a check that has passed isn't run again until the code changes: not by the reviewer, not by the gate, and not because of a commit. Installing other packages counts as a change. Use `crew check --again` if something outside the code has changed, such as `.env`, a variable or a database. To let agents in the background use it, allow `Bash(crew check *)` in your permissions, which `/crew:onboard` offers to do.

**Is it all worth its time?** `crew stats` shows, for this repo:

- how often the check ran, how long it usually takes, how often it sent Claude back or wasn't needed, and whether its results are steady
- for each agent, how often it ran, for how long and on which model. For the reviewer and the tester also how often they found something, and how many agents never came back

```
The check, over 12 days, in all worktrees of this repo
  ran           48 times: 9 s in the middle, 31 s at most
  failed        11 (23%), 8 of them at the gate, which sent Claude back
  ...
Agents
  reviewer      9 times: 95 s in the middle, 210 s at most, on claude-opus-5-6. 3 of 9 asked for a fix
```

It reads two small files in `.git` that hold times, results and the names of agents, and no code, output or messages. A reviewer that never finds anything in your work is a reason to ask for fast mode more often.

The guard on risky commands catches mistakes. It is not a security boundary. For secrets and production, [docs/security.md](docs/security.md#make-it-stronger) shows what to set up besides.

**Long conversations.** When a conversation fills up, Claude Code replaces it with a summary. In our tests, that summary kept everything the user had said, but almost nothing that Claude had only seen in command output. The note fixes that, and makes each compaction about 20 seconds slower. For rules that must always hold, `CLAUDE.md` is still the best place, because it is read again after every compaction.

## Worth adding

These are separate projects, so nothing here installs them. Add one when you have the problem it solves, because [more skills is not better](docs/RESEARCH.md#which-skills-belong-here).

| Add | When | Know first |
| --- | --- | --- |
| `/plugin install typescript-lsp@claude-plugins-official` (also `pyright-lsp`, `gopls-lsp`, `rust-analyzer-lsp`, `swift-lsp` and more) | You want Claude to see type errors right after an edit | Needs that language's server installed |
| [Impeccable](https://github.com/pbakaus/impeccable): `/plugin marketplace add pbakaus/impeccable`, then install it from `/plugin` | You build user interfaces and they look generic | Adds its own hook and goes online for updates and design ideas |
| [Elephant-Goldfish](https://github.com/google/elephant-goldfish-model): `/plugin marketplace add google/elephant-goldfish-model`, then `/plugin install egm@egm` | A design is big enough to deserve several rounds of review | One review runs about nine agents. `/crew:spec` has the core idea built in |

## Windows

You need [Git for Windows](https://git-scm.com/downloads/win), because the hooks and `crew` are Bash scripts and run in the Git Bash that comes with it. The installer finds it, offers to install `jq`, and makes `crew` work in PowerShell, Command Prompt and Git Bash.

What is different:

- `crew run` and `crew fan` start agents in the background, and `crew ls` lists them. cmux is for macOS, and tmux doesn't come with Git Bash.
- The quality gate runs your check in Git Bash, even if Claude uses PowerShell for everything else. So `crew.check` has to be a command that works there, as `npm test` does.
- The guard watches PowerShell commands too, including `Remove-Item -Recurse` on a whole home, drive or working folder.
- If Claude Code says it can't find Git Bash, [set `CLAUDE_CODE_GIT_BASH_PATH`](https://code.claude.com/docs/en/setup#set-up-on-windows) to your `bash.exe`.

Prefer WSL? Follow the Linux instructions inside it. You also get tmux, and Claude Code's [sandbox](https://code.claude.com/docs/en/sandboxing), which doesn't exist on Windows itself.

## Change it

Everything is Markdown and short shell scripts in [`plugins/crew`](plugins/crew). Changes apply to your next session.

```bash
bash tests/run.sh                         # test the hooks and the launcher
bash tests/windows.sh                     # test what is different on Windows, from any system
claude --plugin-dir ./plugins/crew        # try your edits without installing
bash tests/run.sh gate                    # one part of them: guard, graph, gate, weak, crew, bench or install
bash tests/real.sh                        # install, upgrade and remove with the real Claude Code, in a folder of its own
bash tests/outdated.sh                    # is there something newer than what we hold?
bash tests/bench.sh                       # compare Claude with and without the crew. Uses your quota
bash tests/browser.sh                     # how many planted bugs crew:tester finds. Uses your quota
```

**The benchmark** has 26 tasks with hidden checks, in JavaScript, Python and Bash. `--list` shows them, `--task` and `--kind` pick some, and `--dry-run` says what a run would cost. `--mode fast --mode deep` compares the modes, and `--arm old=<folder> --arm new=<folder>` two versions of the crew. Do that before you change a prompt, a rule or a model here.

It shows how many were solved and in what range the true rate probably lies, the usual cost and its spread, what a solved task costs, and whether a difference between two setups could be chance. Sessions that were cut off or couldn't run are counted apart. `--judge 6` has six pairs of diffs compared by a model that doesn't know whose they are. Results are added to `tests/bench/history.tsv`, and `--history` shows them by version.

**Models.** To change one agent, edit the `model:` line in [`agents/`](plugins/crew/agents). To change them without touching this folder, which keeps `git pull` simple, use `env` in your `~/.claude/settings.json`:

| To | Set |
| --- | --- |
| Choose which version `opus`, `sonnet` or `haiku` means | `ANTHROPIC_DEFAULT_OPUS_MODEL`, `ANTHROPIC_DEFAULT_SONNET_MODEL`, `ANTHROPIC_DEFAULT_HAIKU_MODEL` |
| Run every agent on one model | `CLAUDE_CODE_SUBAGENT_MODEL`, and `CLAUDE_CODE_SUBAGENT_MODEL_FORCE=1`. Without the second, the agents' own `model:` lines win |

**What it costs you.** `/usage` in Claude Code shows the cost of a session by model, and how much of your plan went to agents and plugins. For a team, Claude Code can [send the same numbers to your own dashboard](https://code.claude.com/docs/en/monitoring-usage). So the crew keeps no records of costs. What Claude Code doesn't show is how the gate did and what the agents found, which is what `crew stats` is for.

## When something is wrong

Start with `crew doctor`.

| What you see | Why, and what to do |
| --- | --- |
| The gate never runs | It is off until the repo has a check: `git config crew.check`. It also waits while agents are still working, and skips plan mode |
| "the check did not finish" | Usually a test runner that stays open to watch files. Use its one-off mode, such as `vitest run`. Or the check is too slow: keep the quick tests in the gate, and the rest in CI |
| The check fails on something that was broken before | Claude is told to say so and stop. Fix it, or leave that part out of `crew.check` |
| "nothing has changed since the check failed" | The check still fails on the same code, so the gate didn't run it again. If you fixed something outside the code: `crew check` |
| `crew check` says "passed already", but you changed something outside the code | `crew check --again` |
| A background agent waits for ever | It is probably asking for permission. Open it from `crew ls`, or allow the command in your settings |
| An agent uses an old model | Claude Code is too old: `claude update` |
| The hooks do nothing | `jq` is missing. You are told so after each turn |
| "this version of graphify answers in a way that crew can't read" | It is newer than the one that `crew` knows. `crew doctor` shows the command that installs that one |
| The installer says "this did not:" | Those extras are missing, and the rest works. The reason is further up. Solve it, and run the installer with the same options |
| "Not everything could be removed" | Claude Code refused a step. Keep the folder, because the plugin still runs from it, and try again |
| `crew doctor` says "this setup was tested with" another version | Something was updated by itself or by you. That is fine, until it breaks. The line says how to go back |
| An agent is refused with "you only read here" | It is an agent that reviews or tests, and the command would change a file of yours. Let `crew:implementer` do it, or do it yourself |
| Your files aren't formatted any more | The formatter is committed to the repo, and the hook won't run a program that came with a clone. Install it instead |
