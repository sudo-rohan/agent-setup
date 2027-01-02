# Improvement roadmap

What to do about the [audit](engineering-audit.md), and what was left out of the improvement plan and why. Written on 2 January 2027.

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

## Not done, and why

| From the plan | Why not |
| --- | --- |
| **New or merged agents** (phase 2) | The roles already match the plan one for one. Nothing overlaps |
| **Critical, High, Medium and Low** for review findings (phase 4) | The reviewer already sorts findings into those that block and those that don't, which is the only difference that changes what happens next. PR #9 is open and improves this part, so it was left alone |
| **A system that detects each project's tools** (phase 3) | `/crew:onboard` does this once, by running the commands and keeping those that work. A detector would have to guess each time. The project's own command can hold any check in the plan, in any order |
| **A skill for performance** (phase 5) | Tried without one: Claude measured before and after by itself, and wasn't misled by a wrong hint. Advice that changes nothing costs tokens |
| **A stored summary of the project** (phase 7) | That is `CLAUDE.md`, which `/crew:onboard` writes. A second one would go stale |
| **A command that finds overlapping changes between worktrees** (phase 8) | `git merge` reports them at the same moment you would ask. `/crew:parallel` already merges one at a time with a full check after each |
| **Changes to test-first** (phase 9) | Already based on a comparison of four ways of working |
| **Telemetry of its own** (phase 10) | Claude Code has it: `/usage`, and OpenTelemetry for teams, by model and by agent. A copy would read files whose format isn't documented. `tests/bench.sh` measures what neither does, which is whether the crew is worth it |
| **More CI for this repo** (phase 11) | It already lints and tests on three systems. There is nothing to build, no types and no dependencies to scan |
| **Nine documents** (phase 12) | Seven would repeat the README, which the plan also asks to avoid. Only security needed its own page |

## Needs you

These change settings or make promises in your name.

- **Secret scanning and push protection are off** for this public repo. They are free: *Settings → Advanced Security*.
- **There is no licence**, so strictly speaking nobody may reuse this, and the plugin directory would refuse it.
- **PR #9** touches the README and the version number too. Whichever is merged second needs its version line fixed.

## Worth finding out

- **Is a review worth its price on bigger work?** The review of this change says yes, but that is one case. The tasks in the benchmark are too easy to tell: Claude got them right alone. This needs harder ones, across more files, including a database migration and a refactoring, which the benchmark doesn't have yet.
- **How good is the code to a person's eye?** The plan asks for somebody to judge it without knowing which setup wrote it. `tests/bench.sh` keeps every diff for that.
- **Does the search for missing tests raise false alarms in real projects?** It was tried on small examples only.
