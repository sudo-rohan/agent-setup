---
name: spec
description: Turn a rough idea into a short, checkable spec before any code is written. Use when a feature request is vague, when the user says "spec this" or "let's plan", or when two readings of the request would lead to different builds.
argument-hint: "[idea]"
---

# Write a spec

Building the wrong thing is the slowest way to ship. Settle what "done" means first.

1. **Read before asking.** Look at the code this touches. Never ask the user something the repo can answer.
2. **Ask only what changes the build.** Ask about scope, behaviour in the awkward cases, and what is out. Offer your recommended answer with each question. Ask them together, and stop when the remaining unknowns have a sensible default. State those defaults.
3. **Write `SPEC.md`** (or the location the repo already uses), on one page:

   ```markdown
   # <Feature>
   **Goal:** who gets what, in one or two sentences
   **Done when:** a list of checks, each a command to run or something a person can see
   **Not doing:** what was considered and left out
   **Approach:** the main decision and the files it touches
   **Tasks:** each with its files and its check, marked where tasks can run at the same time
   ```

4. If the approach has a real trade-off, get it from `crew:architect` instead of guessing.
5. **Have it read cold.** Send `crew:reviewer` the path to the spec and nothing else: no summary, no history, no hint about what worries you. You know too much to notice what the page leaves out, and a reader who has only the page will trip over it. Fix what you can answer, and take the rest to the user. If the fixes were big, do it once more. Skip this step for a small change.

Show the user the spec and wait for a yes. Suggest `/clear` followed by `/crew:build SPEC.md`, because a fresh context builds better than one full of discussion.
