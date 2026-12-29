# agent-setup

One command turns Claude Code into a small engineering team: Opus thinks and drives, Sonnet writes the code, Haiku does the legwork. It comes with skills for building and shipping, checks that run by themselves, and a way to run several agents at once.

## Set it up

```bash
gh repo clone sudo-rohan/agent-setup ~/.agent-setup && ~/.agent-setup/install.sh --cmux
```

Leave out `--cmux` if you don't want the [cmux](https://cmux.com) terminal. If Claude Code is missing, the installer offers to install it. You need `git`, `jq` and [`gh`](https://cli.github.com).

Then, in each project:

```bash
claude            # new sessions have the crew
/crew:onboard     # once per repo: finds the test commands and turns on the quality gate
```

| | |
| --- | --- |
| Update | `git -C ~/.agent-setup pull` |
| Check | `crew doctor` |
| Remove | `~/.agent-setup/install.sh --uninstall` |

The installer adds one plugin and one `crew` command. It doesn't touch your `CLAUDE.md` or your other settings.

## Who does what

The session you type into is the **driver**. It owns the goal, splits up the work, hands it out and checks what comes back.

| Role | Model | Effort | What it does | Can edit? |
| --- | --- | --- | --- | --- |
| **driver** (your session) | Opus | medium | Plans, delegates, checks, makes small edits | yes |
| `crew:architect` | Opus | high | Hard design choices, bugs that survived two fixes | no |
| `crew:implementer` | Sonnet | medium | Writes code and tests from a brief | yes |
| `crew:reviewer` | Opus | high | Reviews the diff with fresh eyes | no |
| `crew:scout` | Haiku | medium | Opens files, finds things, traces usages | no |
| `crew:runner` | Haiku | low | Runs tests and builds, reports only the failures | no |

You don't need to name them. The driver picks. You can also ask directly: "use crew:scout to find where sessions expire".

"Can edit: no" is enforced for the scout, which has no tool that could change a file. The architect, reviewer and runner have a shell for running commands, so for them it is an instruction.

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

If something fails, the work moves up: Sonnet retries at high effort, then the driver takes over. If the architect is wrong twice, it runs once more on Fable.

Sources and the full reasoning are in [docs/RESEARCH.md](docs/RESEARCH.md).

## Skills

| Skill | What it does | Who starts it |
| --- | --- | --- |
| `/crew:onboard` | Finds the commands that work, writes a short `CLAUDE.md`, turns on the gate | you |
| `/crew:spec` | Turns a rough idea into a one-page spec with checks | you or Claude |
| `/crew:build` | Scout, plan, write, test, review | you or Claude |
| `/crew:tdd` | Writes the failing test first | you or Claude |
| `/crew:debug` | Finds the cause before changing code | you or Claude |
| `/crew:parallel` | Splits work so that agents don't collide | you or Claude |
| `/crew:ship` | Checks, reviews, commits, opens the PR. Never merges | you |

A normal feature goes `/crew:spec` → `/clear` → `/crew:build SPEC.md` → `/crew:ship`.

Claude Code already has `/code-review`, `/simplify`, `/batch` and `/security-review`, so this doesn't copy them.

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
- Every agent is a full session on your quota. `fan` stops at 5 unless you raise `--max`. Three to five is about what one person can review.
- If your app needs ignored files such as `.env`, list them in `.worktreeinclude`. Each worktree gets a copy.

## Checks that run by themselves

| When | What happens |
| --- | --- |
| Claude finishes a turn that changed files | Runs your repo's check. If it fails, Claude goes back and fixes it, up to 3 times |
| Claude edits a file | Formats it with the formatter your project already uses (Prettier, Biome, Ruff, gofmt, rustfmt) |
| Claude is about to force push, `reset --hard`, `git clean`, or `rm -rf` a whole folder | Asks you first |
| Claude tries `--no-verify` | Refused, and told to fix the problem |

The first one is the **quality gate**, and it does the most for quality. It is off until you give it a command, which `/crew:onboard` does for you:

```bash
git config crew.check "npm run typecheck && npm test"
```

Keep it to about a minute. `git config --unset crew.check` turns it off. It lives in `.git/config` on purpose: that file isn't part of a clone, so nobody else's repo can use it to run commands on your machine.

The guard on risky commands catches mistakes. It is not a security boundary.

## Worth adding

These are separate, so nothing here installs them. Each one runs inside Claude Code:

| Add | Why |
| --- | --- |
| `/plugin install typescript-lsp@claude-plugins-official` (also `pyright-lsp`, `gopls-lsp`, `rust-analyzer-lsp`, `swift-lsp` and more) | Claude sees type errors right after an edit and jumps to definitions instead of searching. Needs that language's server installed |
| `/plugin install superpowers@claude-plugins-official` | A stricter, fuller workflow. It overlaps with these skills, so choose one |

## Change it

Everything is Markdown and short shell scripts in [`plugins/crew`](plugins/crew). To change a model, edit the `model:` line in [`agents/`](plugins/crew/agents). Changes apply to your next session.

```bash
bash tests/run.sh                         # test the hooks and the launcher
claude --plugin-dir ./plugins/crew        # try your edits without installing
```
