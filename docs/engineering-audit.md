# Engineering audit

Done on 2 January 2027, on `main` at 2249227 (crew 0.7.0), with Claude Code 2.1.358 on macOS. Every file was read, both test suites were run, and the hooks were tried against cases that the tests don't cover. What to do about it is in the [roadmap](improvement-roadmap.md).

## In short

The setup is in good shape and already does most of what the improvement plan asks for. The plan's main worry, that simple tasks set off the whole crew, **doesn't happen**: in the baseline below, the driver used no agents for a typo, a one-line change or a small feature.

The real problems were in the opposite direction: ways for work to pass as checked when it was not, and a way for a cloned repo to run its own code.

## How it works

```
you ── driver (your session, Opus)
        │  routing.md: added to each session by session-start.sh
        ├── crew:scout, crew:runner      Haiku    find things, run things
        ├── crew:implementer             Sonnet   writes code from a brief
        ├── crew:architect, crew:reviewer  Opus   decide, review
        └── crew:tester                  Haiku    uses the app in a browser

hooks   guard.sh    before a shell command    asks or refuses
        format.sh   after an edit             the project's own formatter
        gate.sh     before Claude stops       runs crew.check, sends Claude back if it fails
        pre-compact.sh                        what a summary must keep

crew    run, fan    agents in their own git worktrees
        check       the gate's check by hand, remembered by a hash of the code
        graph       questions about the whole codebase, through graphify
```

## Each part

| Part | Verdict | Why |
| --- | --- | --- |
| Six agents | **Keep** | Each has one job, and no two overlap. They already match the roles in the plan |
| `routing.md` | **Improve** | Decides by size ("make the edit yourself when it is small"). Nothing says that a small change can be a dangerous one |
| `crew:reviewer` | **Keep** | PR #9 is open and already adds code quality to it. Not touched here, so that the two don't collide |
| Model choice | **Keep**, document | Aliases in each agent's `model:` line, backed by measurements. Claude Code has settings that change them without editing, which the README doesn't mention |
| Quality gate | **Improve** | The right design. Three holes, below |
| `crew check` | **Keep** | Remembers a pass by a hash of the code |
| Guard | **Improve** | Careful about git. Knows nothing of deploys, databases or secrets, and can't tell a read-only agent from the driver |
| Formatter hook | **Improve** | Uses only what the project has, which is right, but doesn't ask where that came from |
| Compaction note | **Keep** | Measured: 60 of 60 figures kept, against 3 or 4 |
| `crew run`, `crew fan` | **Keep** | One worktree each, and a limit of 5 |
| `crew graph` | **Keep** | Measured, limited to the questions it is good at, and offered only from 300 files |
| Skills | **Keep** | Short, and each adds a concrete step |
| Installer | **Keep** | Safe to run again, respects settings it didn't write, takes its own back out |
| Tests and CI | **Keep** | 227 tests, on Linux, macOS and Windows, with shellcheck |
| Benchmarks | **Add** | Past results are in RESEARCH.md, but the scripts that produced them are not in the repo, so nobody can repeat them |
| A list of what is enforced and what is only asked for | **Add** | Scattered over the README, and incomplete |

Nothing was found that should be removed or replaced.

## Problems found

Each was reproduced before it was written down.

### 1. The gate lets Claude finish when the check takes too long

`hooks.json` gives the gate 600 seconds. Claude Code cancels a hook that runs out of time and ignores it. Tried in a live session, with the time cut to 4 seconds and a check that would have failed after 25: Claude stopped normally, and nobody was told that the check never finished. A test that hangs, or a test runner in watch mode, therefore counts as no problem at all.

### 2. Some git settings blind the gate

The gate reads `git diff`, whose output depends on the user's own git configuration.

| Setting | Effect |
| --- | --- |
| `diff.external` (difftastic and similar tools) | An edit can go unnoticed, so the gate skips the check **and** `crew check` answers "passed already" |
| `color.ui always` or `diff.noprefix` | Skipped tests are no longer noticed |

### 3. Removing single tests goes unnoticed

The README says that Claude is stopped if "tests were deleted or skipped". A deleted test *file* was noticed. Deleting two of the three tests inside a file was not. Nor were `pytest.skip()`, `test.fixme()`, `it.skip.each()` or Ruby's `xit "..." do`.

### 4. A small change to a permission often gets no review

`crew:reviewer` says that it is for "always" reviewing sign-in, payments and migrations, but the driver decides by size first. A new password reset was reviewed in 3 runs of 3. Giving one role access to orders, which takes a few lines, was reviewed in 2 of 5.

### 5. "Read-only" agents share your working folder

The architect, reviewer and runner have a shell. The README says honestly that "can edit: no" is only an instruction for them. A reviewer that runs `git stash` to compare with the old version would take away the files that another agent is editing. Claude Code tells a hook which agent is calling (checked in a live session: `agent_type` is `crew:runner`), so this can be refused instead of asked for.

### 6. Nothing stands in front of a deploy or a database

`terraform destroy`, `kubectl delete`, `vercel --prod`, `npm publish`, `prisma migrate reset` and `DROP TABLE` all pass the guard. So does committing a file that holds a private key. `/crew:ship` says "stop if you see a secret", which is an instruction.

### 7. A cloned repo can run code through the formatter hook

After each edit, `format.sh` runs the project's `node_modules/.bin/prettier`. A repo can commit that file, and then its code runs as soon as Claude edits something. `CLAUDE.md` rules this out for hooks, and it is why the gate reads its command from `.git/config`. Ruff in `.venv` has the same problem.

## Suspected, and fine

- **The weekly cleanup of `.git/crew` could break the code graph**, by deleting the map and keeping the note that says it is fresh. Tried with real graphify: it writes the map again at each refresh, so both get old together.
- **Edits to binary files could be missed** by the hash of the code. They are seen.

## Baseline

Five small tasks on a demo shop, on Opus 5.6, graded by hidden checks. `alone` is Claude Code without the plugin. Run on `main`, before any change. To repeat it: `bash tests/bench.sh`.

| Task | Setup | Passed | Cost | Time | Reviewed |
| --- | --- | --- | --- | --- | --- |
| Fix a typo | alone | 2 of 2 | $0.13 | 6 s | |
| | crew | 2 of 2 | $0.15 | 7 s | 0 of 2 |
| Discount codes for the cart | alone | 2 of 2 | $0.23 | 23 s | |
| | crew | 2 of 2 | $0.31 | 33 s | 0 of 2 |
| Let support staff read orders | alone | 3 of 3 | $0.22 | 18 s | |
| | crew | 5 of 5 | $0.34 | 35 s | 2 of 5 |
| Password reset | alone | 3 of 3 | $0.22 | 23 s | |
| | crew | 3 of 3 | $0.43 | 59 s | 3 of 3 |
| Make a slow report fast | crew | 2 of 2 | $0.24 | 26 s | 0 of 2 |

The only agent used in any run was `crew:reviewer`.

**What this says about the crew itself.** On tasks this small, Claude on its own got everything right too, for about half the price on the two sensitive ones. That agrees with the research in [RESEARCH.md](RESEARCH.md#when-to-delegate): a team pays off when the work is large or splits up, and these tasks are neither.

Test suites: `tests/run.sh` 180 passed in 18 s, `tests/windows.sh` 47 passed in 3 s, both on macOS. CI was green on all three systems.
