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

### Choosing the skills

The two most popular engineering skill sets, [superpowers](https://github.com/obra/superpowers) and [mattpocock/skills](https://github.com/mattpocock/skills), cover nearly the same ground: spec, plan, test first, debug, review, ship. That overlap set the list here. Neither publishes measurements, and neither does this repo. The skills here are written from scratch and kept short, because everything loaded into context costs tokens and attention. The whole plugin adds roughly 560 tokens of skill and agent descriptions to a session, plus a page of routing rules.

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
- Nobody has measured whether these skills improve results on your projects. `claude plugin eval` can run that comparison, with and without the plugin.
