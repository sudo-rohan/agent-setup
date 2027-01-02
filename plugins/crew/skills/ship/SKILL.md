---
name: ship
description: Check, review, commit and open a pull request for the current work.
disable-model-invocation: true
argument-hint: "[anything the PR should mention]"
---

# Ship

Current state:

!`git status --short --branch 2>&1 | head -40 || true`

Extra notes from the user: $ARGUMENTS

1. **Look at the diff.** Read all of it. Take out debug output, stray files and unrelated edits. Stop if you see a secret.
2. **Run the full check** (`crew check --full`, if the repo has a check set) and see it pass. If it fails, fix it or stop. Never skip a hook, or weaken a test to get through.
3. **Review.** If the change is not trivial and nobody has reviewed this version, send it to `crew:reviewer` and fix what blocks. If people can see or click it and nobody has used this version, follow the `test-drive` skill with an Opus tester.
4. **Commit.** If you are on the default branch, create a new branch first. Stage files by name. Follow the message style in `git log`, and say why the change was made. Split unrelated changes into separate commits.
5. **Open the PR.** Push the branch and run `gh pr create` with:
   - what changed and why, in a few plain sentences
   - how it was checked: the command and its result, or a screenshot for something visual
   - what a reviewer should look at closely, and anything untested

A small PR gets reviewed sooner. If this one covers more than one idea, offer to split it.

Give the user the PR link. Do not merge it.
