# Research behind this setup

Written 29 December 2026. Models and prices move quickly, so check the linked pages before relying on a number.

## What this changed about the plan

The starting idea was: Opus thinks, Sonnet writes, Haiku does small jobs, and something drives. The research supports that, with two corrections.

1. **The driver should be Opus, not a separate or stronger model.** See below.
2. **Delegating everything makes results worse.** Splitting pays off when the work is bulky or independent. For connected work, one strong model wins.

## Models

| Model | Input / output per million tokens | Anthropic's advice |
| --- | --- | --- |
| Fable 5.2 | $8 / $40 | The hardest reasoning and the longest tasks |
| Opus 5.6 | $4 / $20 | The starting point for most coding |
| Sonnet 5.6 | $2 / $10 | Well-scoped coding: fixes, targeted code |
| Haiku 5.5 | from $0.10 / $0.50 | High volume, simple, checkable work, subagents |

Source: [models overview](https://platform.claude.com/docs/en/models/overview), [choosing a model](https://platform.claude.com/docs/en/about-claude/models/choosing-a-model).

### Choosing the driver

All of these come from Anthropic's [cost and intelligence guide](https://platform.claude.com/docs/en/about-claude/models/optimizing-for-cost-and-intelligence). They are Anthropic's own measurements, mostly on Opus 5.5, Sonnet 5.5 and Haiku 5.5.

**Work bigger than one context window** (finding 130 planted defects in 22 million tokens of code):

| Setup | F1 | Cost per run |
| --- | --- | --- |
| Opus driving Sonnet | 0.831 | $139 |
| Fable 5.2 driving Sonnet | 0.833 | $165 |
| Opus alone, medium effort | 0.827 | $200 |
| Opus alone, high effort | 0.850 | $236 |
| Fable 5.2 alone, high effort | 0.909 | $563 |
| Sonnet alone | 0.760 | $103 |
| Opus driving Haiku | 0.677 | $47 |

- With Sonnet workers, a Fable driver scored the same as an Opus driver and cost 19% more. The workers set the ceiling.
- Fable was best when it did all the work itself, at 2.8 times the cost of Opus. That is why it is the last step on the escalation ladder and not the default.

**Ordinary coding tasks** (134 tasks with hidden tests):

| Setup | Passed | Cost per attempt |
| --- | --- | --- |
| Opus alone, medium effort | 72.1% | $4.78 |
| Opus with Haiku subagents and a delegation prompt | 67.9% | $3.27 |
| Opus alone, low effort | 63.0% | $1.84 |

Haiku helpers saved money and lost quality, about the same trade as turning effort down. So Haiku never writes code here.

### When to delegate

- Anthropic found that delegation came out ahead in only two cases: routine work with a few very expensive outliers, and work larger than one context window. For a single chain of steps, one model at lower effort won every time they measured it.
- An independent test agrees. [Fabio Akita](https://akitaonrails.com/en/2026/04/25/llm-benchmarks-vale-a-pena-misturar-2-modelos/) built the same Rails app with many planner and worker pairs. None beat Opus alone on quality, and nearly all were slower. It was one run per setup on one small project.
- The other side: [Arize](https://arize.com/blog/how-cheap-models-changed-multi-agent-economics/) argues that a strong planner with cheap workers is now the sensible default for work that splits up. It also points out that nearly all the evidence comes from vendors.

This setup's own check, one run each, so treat it as an anecdote: fixing two one-line bugs took 23 seconds and $0.29 when Opus did it alone. Telling it to use the whole crew, review included, took about 70 seconds and $0.65. Both got it right. Given three independent modules and no instruction about agents beyond `/crew:build`, it started three Sonnet implementers at once and then a reviewer.

### Effort

- Medium is the recommended starting level for [Opus 5.6](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-opus-5-6) and [Sonnet 5.6](https://platform.claude.com/docs/en/build-with-claude/prompt-engineering/prompting-claude-sonnet-5-6).
- Running at low effort and repeating only the failures at high cost about 40% less than running everything at high, with the same pass rate. That needs a reliable test. It is why the crew escalates after a failure instead of starting high.
- Finding defects suffers most from low effort: Opus dropped 34 points from medium to low. So the reviewer runs at high.
- [Raise effort](https://claude.com/blog/claude-model-and-effort-level-in-claude-code) when Claude skipped something. Choose a bigger model when it tried properly and was still wrong.

### Considered and left out

- **The advisor pattern**, where a cheap model asks a strong one for help. It gained 1.7 points, at the edge of noise, for 2.1 times the cost.
- **Replacing the main session's prompt with a driver agent.** `claude --agent` swaps out Claude Code's own system prompt. Adding a page of routing rules keeps it.

## What improves quality and speed

From Claude Code's [best practices](https://code.claude.com/docs/en/best-practices) and [cost guide](https://code.claude.com/docs/en/costs):

| Practice | Where it lives here |
| --- | --- |
| Give Claude a check that passes or fails. This is the first recommendation | the quality gate, and a check in every brief |
| Rules with no exceptions belong in hooks, not prose | guard and gate hooks |
| Agree on what "done" means before building | `/crew:spec` |
| Review in a fresh context that did not write the code | `crew:reviewer` |
| Keep long output out of the main context | `crew:scout`, `crew:runner` |
| Keep `CLAUDE.md` short, under 200 lines | `/crew:onboard` aims for 60 |
| Start fresh between unrelated tasks | the spec → `/clear` → build flow |

## Which skills belong here

### The starting set

The two most popular engineering skill sets, [superpowers](https://github.com/obra/superpowers) and [mattpocock/skills](https://github.com/mattpocock/skills), cover nearly the same ground: spec, plan, test first, debug, review, ship. That overlap set the list here. Neither publishes measurements. The skills here are written from scratch and kept short, because everything loaded into context costs tokens and attention. The whole plugin adds roughly 560 tokens of skill and agent descriptions to a session, plus a page of routing rules.

### Why the list stays short

| Study | Finding |
| --- | --- |
| [SWE-Skills-Bench](https://arxiv.org/abs/2603.15401): 98 software skills, 3,920 paired runs | 92 made no significant difference, 4 helped, 2 hurt. The helpful ones gave a concrete step that the agent would otherwise skip. The harmful ones were broad guides or templates that overrode the task |
| [SkillsBench](https://arxiv.org/abs/2602.12670): 84 tasks | One skill added 17.8 points, two or three added 18.6, and four or more added only 5.9 |
| [Skills under realistic conditions](https://arxiv.org/abs/2604.04323) | Claude Opus 4.6 solved 51% with the right skills offered, 44% once unrelated ones were mixed in, and 35% with none |

These used older models, and SkillsBench wrote its skills to fit its tasks. They still point the same way: add a skill only when it makes Claude do something useful that it would not do by itself.

### What was considered

| Candidate | Verdict | Why |
| --- | --- | --- |
| [Graphify](https://github.com/Graphify-Labs/graphify) | **Built in** as `crew graph` | Clear win on whole-codebase questions, none on simple lookups. Measured below |
| [Elephant-Goldfish](https://github.com/google/elephant-goldfish-model) (published by Google, not an official product) | **Core idea built in**, full plugin optional | The author of a spec can't see what it leaves out, so a fresh agent reads it with no background. The full version runs about nine reviewers per review and has no published measurements |
| [Ponytail](https://github.com/DietrichGebert/ponytail) | Optional | Good rules against over-building, and its own benchmark reports 53% less code. Adding similar rules to `crew:implementer` changed nothing in the test below, so they were taken out again |
| [Impeccable](https://github.com/pbakaus/impeccable) | Optional, for user interfaces | The only design skill found with a detector that checks each edit. Not for projects without a UI |
| "Unslop" | Not included | At least a dozen projects share the name. [heydamir/unslop](https://github.com/heydamir/unslop) is for UI and overlaps with Impeccable. [theclaymethod/unslop](https://github.com/theclaymethod/unslop) and [mshumer/unslop](https://github.com/mshumer/unslop) are mostly for prose, and the first says its latest benchmark did not meet its own bar. For code, a linter does this job better |
| [@cloudflare/oxlint-config](https://github.com/cloudflare/oxlint-config) | Suggested by `/crew:onboard` for TypeScript | A linter rule is enforced every time, and a written rule is not |
| [Agent-Reach](https://github.com/Panniantong/Agent-Reach) | Not included | Lets agents read Reddit, X, YouTube and similar sites. Coding rarely needs that, and Claude Code already has web search and `gh`. It can copy site logins from Chrome, warns that sites may restrict accounts used this way, and has the agent follow install steps from a web page that can change. If you need it, use a spare account |
| [Superpowers](https://github.com/obra/superpowers), [mattpocock/skills](https://github.com/mattpocock/skills) | Not included | Good, but they cover the same ground as the skills here |
| Framework skills, such as [shadcn's](https://github.com/shadcn-ui/ui) | Add per project | Useful only where that framework is used |

## The code graph

Measured with graphify 0.9.130 on one private TypeScript repo of about 1,800 code files. The answer key came from a separate import scanner written for the test, and from plain text search.

**Simple lookups** (Haiku, 4 questions, 3 runs per setup): who calls a function, and who imports a file.

| Setup | Correct | Tokens per question |
| --- | --- | --- |
| Search only | 12 of 12 | 13,600 |
| Graph and search | 12 of 12 | 18,500 to 20,200 |

**Circular imports across the repo** (Haiku, 3 runs per setup):

| Setup | Full answer | Time | Tokens |
| --- | --- | --- | --- |
| Search only | 0 of 3, one ran out of time | 53 s | 285,000 |
| Search and shell | 1 of 3 | 71 s | 363,000 |
| Graph | 3 of 3 | 8 s | 32,000 |

The agents without the graph were not allowed to write their own scripts, which would have helped them.

**What depends on this file, three levels out** (Opus, 3 runs per setup, scripts allowed):

| Setup | Correct | Time | Cost |
| --- | --- | --- | --- |
| No plugin | 3 of 3 | 49 s | $0.25 |
| Raw graphify output | 3 of 3 | 49 s | $0.27 |
| `crew graph affected` | 3 of 3 | 17 s | $0.11 |

The middle row is the lesson. Opus asked the graph, did not trust the answer because it did not show distances, and checked it all again with a script. Grouping the files by distance removed the doubt. Checked on 24 random files, the answers never missed a file. 21 matched exactly, and 3 listed one or two extra out of more than 200.

**Limits found**

- Function calls made in tests were missing: graphify reported no tests for a function that has one. So `crew graph` does not offer that question, and warns about the others that depend on calls.
- Graphify's own git hook skips worktrees, where parallel agents work. `crew graph` refreshes before each answer instead, and keeps one map per worktree.

**What others found.** An [independent test](https://dev.to/harrisonsec/i-tested-codegraph-on-hono-the-tool-call-savings-reproduce-the-cost-savings-dont-389p) of a similar tool also saw broad questions get 29% cheaper and narrow ones 22% to 43% dearer. A [study of 31 languages](https://arxiv.org/abs/2603.27277) measured 10 times fewer tokens and somewhat lower answer quality, 83% against 92%. Graphify's own "71.5x" compares it with reading every file in the project, which no coding agent does.

## Changes tested before they were kept

| Change | Test | Result |
| --- | --- | --- |
| A fresh agent reads the spec cold | A spec with four planted problems, 2 runs | All four found both times, plus real ones that were not planted. About 30 seconds and $0.10 |
| Extra rules against over-building in `crew:implementer` | Two small tasks with hidden tests, 3 runs each, old rules against new | No difference in tests passed or amount of code. **Removed** |

These are small tests on small samples. They are enough to drop something that does nothing, and not enough to promise a number.

## Running agents at once

| Tool | What it is | Verdict |
| --- | --- | --- |
| [cmux](https://github.com/manaflow-ai/cmux) | Free, open-source macOS terminal made for coding agents. Tabs show which agent needs you | **Used here.** It doesn't create worktrees by itself, so `crew` adds that |
| [Background sessions](https://code.claude.com/docs/en/agent-view) | Built into Claude Code: `claude --bg` and `claude agents`. Each gets its own worktree | **Used here** as the default, since it needs nothing installed |
| tmux | The classic terminal multiplexer | **Supported** |
| [Agent teams](https://code.claude.com/docs/en/agent-teams) | Agents that message each other. Experimental, and about 7 times the tokens of a normal session when teammates run in plan mode | Available as `crew team` |
| Conductor | A polished Mac app for parallel agents. Closed source, according to comparison articles | A good choice if you prefer an app to a terminal |
| Claude Squad | A terminal manager built on tmux and worktrees | Does much the same as `crew` with tmux |

Claude Code's docs suggest 3 to 5 teammates, which is where the limit of 5 in `crew fan` comes from.

## Not proven

- The benchmarks above predate Opus 5.6 and Sonnet 5.6. The prices are the same, but the scores may differ.
- `crew` was tested with stand-ins for cmux and tmux, not the real programs. The cmux options were checked against its source code.
- The graph was measured on one TypeScript repo. Other languages and sizes may differ, and the 300-file cut-off is a judgement, not a measurement.
- Nobody has measured whether these skills improve results on your projects. `claude plugin eval` can run that comparison, with and without the plugin.
