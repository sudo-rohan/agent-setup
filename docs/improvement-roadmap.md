# Improvement roadmap

What was done about three improvement plans, and what was left out and why. Written on 2 January 2027.

- [Round three](#round-three): reliability and validation, version 0.10.0.
- [Round two](#round-two): a plan of 18 points for the next phase, version 0.9.0.
- [Round one](#round-one): the [audit](engineering-audit.md) of the whole setup, version 0.8.0.

# Round three

A plan in eight parts for reliability and validation, version 0.10.0. First the code was held against it, and each suspected problem was reproduced. Then only what was broken, or worth its upkeep, was changed.

**In short:** the installer could lose your original settings, and say that something was removed when it wasn't. Ponytail, which runs code in every session, followed whatever its author pushed last. The guard missed simple detours. The benchmark counted a usage limit as a wrong answer. Those are fixed. No agent or skill was added, and small work starts as fast as before.

## What was really broken

Each was seen to happen before it was fixed, and nearly all have a test that fails on the old code.

| | What happened | Where |
| --- | --- | --- |
| 1 | `settings.json.before-crew`, "the file as it was", already held the crew's own entries. Claude Code writes them before the copy was made. Uninstalling then wrote over the copy. Only the real Claude Code shows this: the stand-in in the tests never wrote to the file | `install.sh` |
| 2 | If Claude Code refused to remove the plugin, the uninstaller still said "Removed. You can delete the folder", from which the plugin was still running | `install.sh` |
| 3 | If an extra failed, such as npm without the right to write, the installer ended there, without a word about the rest | `install.sh` |
| 4 | The settings file was emptied and then written. A crash in between leaves half a file | `install.sh` |
| 5 | Ponytail was installed from its newest commit, and so was each update. playwright-cli was whatever npm had that day | `install.sh` |
| 6 | `crew fan` stopped at the first agent that couldn't start, and didn't say that the others never did. With a mistake in line 3, lines 1 and 2 were already running | `crew` |
| 7 | In tmux and cmux, `crew run` said "started" when it wasn't | `crew` |
| 8 | `crew doctor` could say that an installed plugin is missing, now and then, because of how `pipefail` and `grep -q` work together | `crew` |
| 9 | The guard let through `bash -c "git commit --no-verify"`, `find . -delete`, `ls \| xargs rm -rf`, `rm -rf "$PWD"`, `rm -rf ~/Documents`, `git restore --source=HEAD~3 .`, `cat ~/.ssh/id_rsa`, and edits to `.git/config` and git's hooks | `guard.sh` |
| 10 | The reviewer and the other readers were refused `git stash`, but not `sed -i` or `rm` on the same files | `guard.sh` |
| 11 | In the benchmark, a session that hit a usage limit was a failed task for $0, which makes a setup look both worse and cheaper. One that ran out of budget was wrong code. One that hung was waited for, for ever. And the first setup always went first | `bench.sh` |
| 12 | `crew:tester` left its browsers open, invisible, for an hour each. After ten runs there were 38 | `tester.md` |
| 13 | `security.md` called the sandbox "a real wall" and the answer for code that you don't trust. Claude Code's own documentation says that it isn't a security boundary | `docs` |

## The plan, point by point

**Was** says how it was before: in place, partly, or missing. **Upkeep** is what it will cost to keep.

| Point | Was | Now | Upkeep |
| --- | --- | --- | --- |
| **1. Benchmark:** median, variance, success, cost per solved task | partly | Done, with the range in which the true rate lies | Small: one script, tested with made-up numbers |
| Failed and unfinished runs counted apart | missing | Done, each with its reason | Small |
| Order by lot, pairs compared | missing | Done. Says when a difference could be chance | Small |
| Independent look at the diffs | missing | `--judge`: blind, and which one comes first is by lot | Small |
| History | missing | `tests/bench/history.tsv`, and `--history` | None |
| 40 to 60 tasks, several languages | 15, in JavaScript | **26**, also in Python and Bash. See below | Medium: each has a check and a solution |
| **2. Security:** what is enforced and what is asked for | in place | Kept up to date, with a table of differences between systems | Small |
| Readers can't write | partly: git only | Shell commands too. Still a pattern, and [why it can't be more](security.md#only-asked-for) | Medium: about 60 lines of Bash |
| Sandbox | mentioned | `crew doctor` says whether it is on, and what is missing on Linux. Not switched on for you: it breaks Docker and some other tools, and it is your setting | Small |
| Indirect commands, secrets | partly | Done, for the ones above. The tests also name what still gets through | Medium |
| Hostile text in a repo | documented | Measured with a task. No rule was added, because [it wasn't needed](RESEARCH.md#round-three) | None |
| **3. Installer:** all nine points | partly | Done. `tests/real.sh` tries it with the real Claude Code | Small |
| **4. Browser tester:** keyboard, names for screen readers, screen sizes, lost connection, sessions, two tabs | missing | One more pass. It finds [14.3 of 15 planted bugs instead of 9.3](RESEARCH.md#a-sixth-pass-for-the-customer-tester), for $0.37 instead of $0.15 | Small. The prompt is 210 words longer, which only the tester pays for |
| A benchmark for it, with false alarms and cost | the numbers were there, but not the apps | `tests/browser.sh`: a demo app with 15 planted bugs, each proven by a script | Medium: the demo app |
| Errors in the console, no browser for changes that nobody sees | in place | Left alone | None |
| **5. Supply chain** | graphify held below 0.10 | One list, exact versions, a commit for Ponytail, `tests/outdated.sh`, and a weekly run in CI | Somebody has to read Ponytail's hooks before it moves |
| **6. Observability** | the gate only | How often each agent ran, for how long, on which model, what it found, and how many never came back | Small: one hook, 25 lines, that runs only when there is an agent |
| **7. Compatibility** | three systems, with a stand-in for Claude Code | The real one too, oldest and newest | Small |
| **8. Recovery** | locks, endless checks | Damaged state, git's own lock, a closed terminal, a killed gate, a session that goes on later, agents that can't start, work left in worktrees | Small |

## Not done, and why

| From the plan | Why not |
| --- | --- |
| **40 to 60 benchmark tasks** | The limit isn't the number of tasks but how hard they are: both versions solved all eleven new ones, which were written to be hard. A hundred that all pass say no more than ten. 26 tasks in two setups, three times each, already cost about $65. Add one when real work goes wrong, because that is a task known to be hard |
| **Tasks in real, large repositories** | This is what is missing most, and what small tasks can't replace. It needs projects to be downloaded at a fixed commit, their tools installed, and $2 to $5 a run. That is a project of its own |
| **A sandbox around the agents that only read** | A plugin can't give an agent one, and can't do it from a hook without breaking your permission rules. [More](security.md#only-asked-for) |
| **A rule against hostile text** in every session | It would cost words in each session of every user, and changed nothing that could be measured |
| **Comparing pictures** before and after (visual regression) | Needs pictures to compare with, from the same machine, and raises an alarm at every intended change. Playwright has it built in for projects that want it: `toHaveScreenshot` in `crew.full` |
| **Costs, tokens and modes** in `crew stats` | Claude Code has costs by model and agent in `/usage`. Hooks aren't told what something cost, and the mode is only a word in Claude's answer. The benchmark compares modes, and there the cost is known |
| **A test on a machine that restarts** | The tests kill the gate with SIGKILL, which is the same to it: nothing gets to clean up |
| **Every supported Claude Code** | The oldest and the newest. In between would be about a hundred versions |
| **Live agents in CI** | Needs a key in a public repo, and costs money at each push |

## Needs you

- **Secret scanning and push protection are still off** for this public repo, and there is still no licence. Both are from round one.
- **After the update, run the installer once with `--yes`**, or answer yes, if Ponytail should be held to its version. Until then, it goes on following its newest code.

# Round two

Each of the 18 points was held against the code first. Most were in place already. Where something looked weak, it was reproduced before anything was changed, and it was only changed if that made work safer, faster or cheaper.

**In short:** the gate could still be fooled, and it wasted time. Two agents could be sent to the same worktree. Reviews were often started too early. Those are fixed. No agent, framework or service was added.

## Done

| Point of the plan | How it was | What changed | What it brings | Cost to keep | How it was tested |
| --- | --- | --- | --- | --- | --- |
| **2, 4.** Weakened tests | The gate saw deleted and skipped tests. Checks could be taken out of a test, or `"test"` in `package.json` set to `true`, and it passed | It also notices tests with fewer checks, a changed test command, and configs that leave tests out | A pass means as much as it did when the session started | About 25 lines of patterns in `lib.sh` | Tests for each form, and [368 real commits](RESEARCH.md#the-gate) for false alarms |
| **2, 8.** Running the check again for nothing | The same code was checked again after each commit | The gate goes by the content of the files, not by the commit. It remembers the last 20 passes, not one | One run of your check saved per commit | Less code than it sounds: git does the work | Tests, and repos with submodules, unreadable files and no index |
| **2.** Stale results | Installing other packages didn't count as a change | It does, for npm, pnpm, Yarn and pip | No pass from before the packages changed | 2 lines | Tests |
| **2.** Flaky tests | A check that failed and then passed on the same code looked like a fix | Whoever ran it is told that it isn't steady | Nobody mistakes luck for a fix | A small log | Tests |
| **5.** Endless repairs | If the check could not pass, Claude was sent back three times with the same code, and again on your next question | Twice on the same code ends it, and you are told. Going back to a fix that failed counts too | 2 or 3 runs of the check instead of 5 | Replaces a counter | Tests, and [live](RESEARCH.md#the-gate) |
| **2, 8.** Slow checks | One command for everything, so integration tests, a build or a security scan had nowhere to go | `crew.full`, which `/crew:ship` runs, and `crew.ignore` for files that can't break the check. Both are off until you set them | The gate stays quick, and the rest still runs before a pull request | 10 lines | Tests |
| **3, 6.** Reviews of code that wasn't there | 4 of 7 reviews were sent together with the edit. In two, the edit had failed, and the reviewer read the old code | One sentence in `routing.md` | [None of 7](RESEARCH.md#harder-tasks) after that | 30 words in each session | Live, before and after |
| **6, 9.** Two agents in one worktree | `crew fan` with "Fix A" and "fix-a" started both in one worktree, both with the second task | Refused. And `crew run` says so if a worktree of that name exists | No overwritten work | 5 lines | Tests |
| **10.** Gaps in the guard | It let through `curl ... \| bash`, `DELETE FROM users`, `docker compose down -v`, cloud deletions, `prisma migrate deploy` and `rm -rf .claude/worktrees` | Asks first | Fewer mistakes that can't be undone | More patterns, and now and then a question you didn't need | 48 commands, 19 of which must pass |
| **11.** Missing or changed tools | Without `jq`, everything was off and nobody was told. A graphify with other wording would have given "0 files import this" | The first is said after each turn. The second is an error, and graphify is held below 0.10 | No silent failure | 8 lines | Tests, and a live session without `jq` |
| **12.** Installing | Each run rewrote the settings file, even if nothing changed | Writes only if something changes, and keeps a copy. Stops if the crew can't be installed. Going back to an older version is documented | Your settings stay yours | 6 lines | Tests, and the real Claude Code: new, again, upgrade, back, removed |
| **13, 15.** A better benchmark | Five tasks, too easy to tell setups apart | 15 tasks, with races, a migration, a refactoring, a flaky test, and tests graded by planted mistakes. Each has a solution, so CI proves for free that it can be solved and isn't yet. Compares modes, tokens, turns and trips back from the gate | A change to a prompt or model can be measured | The tasks are small and don't change | Every task, both ways. 32 live runs |
| **14.** Telemetry | Nothing recorded how the gate did | `crew stats`: runs, failures, time, runs saved, unsteady results | Shows if the gate is worth its time in your project | 20 lines. No code, output or names are stored | Tests |
| **18.** Documentation | No routing table by kind of work, nothing on hostile text or packages | Both added, and the new settings | | | Each claim held against the code |

## Not done, and why

| Point of the plan | Why not |
| --- | --- |
| **1. A classifier that picks the model** | The modes do this, in the driver's head and for no extra call. On the ten new tasks the driver used no agent for four of them, and cost the same as Claude alone. A plugin can't change the model of your own session |
| **3. More rules for the reviewer** (API compatibility, performance, concurrency) | Tried without: it found a renamed public field, a query per row, a wrong time unit and the missing tests in 2 runs of 2, with place, proof and fix. Rules that change nothing cost tokens |
| **3. A second review each time** | Only in `/crew:build`, in deep mode, and if the fixes are more than a line or two. This rests on one case, the review in round one |
| **4. Mutation testing as a feature** | Measured before: twice the cost, nothing more caught. The benchmark uses it to grade tests, where it is the right tool |
| **5. Sorting failures into kinds by pattern** | Claude reads "connection refused" as well as a pattern does, and said the right thing in 4 runs of 4. The waste was in the retries, and that is fixed |
| **7. A file with the state of the task** | The note before compaction keeps 60 of 60 details, and Claude Code has a task list. A second copy would go stale |
| **8. Running checks in parallel, choosing tests by what changed** | Your test runner does this better: `vitest --changed`, `nx affected`, `turbo`. Put it in `crew.check` |
| **9. A command that cleans up worktrees** | Claude Code does it, and keeps those that hold work. A second cleaner is a second way to lose something |
| **11. Checksums for downloads** | The setup downloads no files itself. It uses package managers and Claude Code's own installer, which check theirs |
| **13. 20 to 50 tasks, every mode, repeated** | 50 tasks in five setups, three times each, is about $350. 15 tasks that are hard in different ways tell more than 50 that all pass. Add one when something goes wrong in real work |
| **15. Live benchmarks in CI** | They need an API key in a public repo and cost a few dollars for each push. `CLAUDE.md` says to run them before a change to prompts, roles or models |
| **16, 17. Status messages and a report format** | The driver names its mode, the gate shows a line while it runs, and the skills say what to report. In the live runs the reports named what wasn't checked |

## What the benchmark says about the crew

On ten new tasks, Claude alone and Claude with the crew both got **10 of 10**. The crew cost **$0.48 instead of $0.27** a task, and took 75 seconds instead of 30. All of the difference comes from the six tasks that it had reviewed: on the other four, it cost the same.

None of those reviews found a mistake that the hidden checks look for. So for work of this size, deep mode is insurance and not a better builder. If that isn't worth it to you, say "use fast mode". The one case for it is still the review in round one, where 200 lines of Bash had 19 problems.

# Round one

## Done

None of these needs another one first, and each can be undone by itself.

| # | What was wrong | What changed | Files | Effort | Risk | How it was tested |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | A check that hangs let Claude finish as if all were well | The gate stops it after 9.5 minutes, or `crew.timeout`. Claude is told, and if it happens again, so are you | `gate.sh`, `lib.sh` | Medium | A check that needs longer now fails instead of being ignored | Tests, and a live session |
| 2 | The user's git settings could hide changes from the gate | It reads changes without those settings | `lib.sh` | Small | None found | A test for each setting |
| 3 | Taking single tests out of a file went unnoticed | The gate looks for each test that is gone, in JavaScript, Python, Go, Ruby, Rust, Java and C#. Renaming or moving one is fine. More ways to skip a test are known | `lib.sh` | Medium | Turning three tests into one table of cases is reported too. Claude only has to explain it once | Tests in each language |
| 4 | Care was matched to the size of a change, not to its risk | Fast, standard and deep mode, chosen by what a mistake would cost, said out loud, and yours to override | `routing.md` | Small | About 110 more words in every session. Sensitive changes cost about half as much again | [Measured](RESEARCH.md#modes) |
| 5 | Agents that only read could change the shared folder with git | Refused for the architect, reviewer, runner and tester | `guard.sh` | Small | A reviewer that wants the old version has to use `git show` or a worktree. It is told so | Tests, and a live session |
| 6 | Nothing stood before a deploy, a release or a dropped table | Asks first. So does a commit that adds a key or `.env` | `guard.sh`, `lib.sh` | Medium | An extra question for people who deploy from their machine. Matches patterns, so it can be got round | Tests, and three permission modes tried live |
| 7 | A cloned repo could run code through the formatter hook | The hook skips a program that git tracks | `format.sh` | Small | A project that commits its formatter isn't formatted | Tests |
| 8 | Onboarding didn't mention secrets or CI | Offers to block `.env`, and to run the gate's command in CI | `onboard/SKILL.md` | Small | None: it asks | [Measured](RESEARCH.md#changes-tested-before-they-were-kept) |
| 9 | Past measurements could not be repeated | `tests/bench.sh`: five tasks, hidden checks, cost, time and agents for each setup | `tests/bench*` | Medium | Uses your quota, so nothing starts it by itself | With a stand-in for Claude, and for real |
| 10 | No single place said what is enforced | `docs/security.md`, and new README sections on modes, models and problems | `docs`, `README.md` | Small | | Each claim was checked in the docs or by trying it |

**Two reviews of this change** by `crew:reviewer` found what its tests had missed. The first found ten problems, five of them blocking: for one, any new test hid a removed one. The second checked those fixes and found nine more, four of them blocking, including two things that the fixes had broken. All are fixed, nearly all with a test that failed first. The two took 12 minutes and $3.61. The last fixes were tested but not reviewed again.

## Not done in round one, and why

| From the plan | Why not |
| --- | --- |
| **New or merged agents** (phase 2) | The roles already match the plan one for one. Nothing overlaps |
| **Critical, High, Medium and Low** for review findings (phase 4) | The reviewer already sorts findings into those that block and those that don't, which is the only difference that changes what happens next. PR #9 has since improved this part |
| **A system that detects each project's tools** (phase 3) | `/crew:onboard` does this once, by running the commands and keeping those that work. A detector would have to guess each time. The project's own command can hold any check in the plan, in any order |
| **A skill for performance** (phase 5) | Tried without one: Claude measured before and after by itself, and wasn't misled by a wrong hint. Advice that changes nothing costs tokens |
| **A stored summary of the project** (phase 7) | That is `CLAUDE.md`, which `/crew:onboard` writes. A second one would go stale |
| **A command that finds overlapping changes between worktrees** (phase 8) | `git merge` reports them at the same moment you would ask. `/crew:parallel` already merges one at a time with a full check after each |
| **Changes to test-first** (phase 9) | Already based on a comparison of four ways of working |
| **Telemetry of its own** (phase 10) | Claude Code has it: `/usage`, and OpenTelemetry for teams, by model and by agent. A copy would read files whose format isn't documented. `tests/bench.sh` measures what neither does, which is whether the crew is worth it. (Round two added `crew stats`, for the gate only) |
| **More CI for this repo** (phase 11) | It already lints and tests on three systems. There is nothing to build, no types and no dependencies to scan |
| **Nine documents** (phase 12) | Seven would repeat the README, which the plan also asks to avoid. Only security needed its own page |

## Needs you

These change settings or make promises in your name.

- **Secret scanning and push protection are off** for this public repo. They are free: *Settings → Advanced Security*.
- **There is no licence**, so strictly speaking nobody may reuse this, and the plugin directory would refuse it.

## Worth finding out

- **Is a review worth its price on bigger work?** The review in round one says yes, but that is one case. Round two added harder tasks, and Claude got those right alone too. What is left to try is work of several hundred lines in a real codebase.
- **How good is the code to a person's eye?** The plan asks for somebody to judge it without knowing which setup wrote it. `tests/bench.sh` keeps every diff for that.
- **Does the gate notice what matters in real projects?** The rate of questions is known now, 20 in 368 commits. How often a question leads to a better test is not.
- **Is the gate worth its time?** After a few weeks, `crew stats` will say.
