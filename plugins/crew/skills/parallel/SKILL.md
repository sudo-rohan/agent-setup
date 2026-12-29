---
name: parallel
description: Split work across several agents at once without them colliding. Use when there are three or more independent tasks, or when the user asks to run agents in parallel, fan out, or work on several features at the same time.
argument-hint: "[tasks]"
---

# Work in parallel

Parallel agents are faster only when the tasks really are independent. Check that first.

**Two tasks can run together if** they share no files, neither needs the other's result, and each has its own check. If they fail this test, do them in order. Database migrations, lockfiles and shared types nearly always need to go first, alone.

**Then pick the lightest tool that fits:**

| Situation | Use |
| --- | --- |
| Parts of one change, with results needed here | several `crew:implementer` or `crew:scout` agents in one message |
| Separate features, each ending in its own branch | `crew fan tasks.txt`, one session and worktree per task |
| The same edit across many files | the built-in `/batch` |
| Agents that must talk to each other, such as testing rival theories | `crew team` (experimental, uses far more tokens) |

For `crew fan`, write a file with one task per line, as `short-name: full instructions`. Each session starts knowing nothing, so every line needs the goal, the files and the check. Show the user the file and let them start it, because each line is a full session that uses their quota.

Keep to 3 to 5 agents. Beyond that, reviewing the results takes longer than the time saved.

**When they finish,** read each diff, bring them in one at a time, and run the full check after each. Work that passes alone can still break when combined.
