---
name: build
description: Take a feature or fix from request to reviewed, working code by routing each part to the right model. Use for any change bigger than a quick edit, or when the user says "build this" or points at a spec.
argument-hint: "[task or path to a spec]"
---

# Build

Build this: $ARGUMENTS

1. **Define done.** Name the check that will prove it works before you write any code. If the request is too vague for that, use the `spec` skill. If nothing in the repo can check it, make the check the first task.

2. **Learn the ground.** Send `crew:scout` agents, one per question, for the files involved, the existing patterns and the callers. Skip this if you already know.

3. **Plan the tasks.** Use `crew:architect` only for a real trade-off. Then sort the work:
   - Small, or each step depends on the last: do it yourself, in order.
   - Can be described in a brief: one `crew:implementer`.
   - Several tasks that share no files: several implementers at the same time.

   When tasks meet at an interface, write that interface yourself first.

4. **Implement.** Give each implementer the goal, its files, the constraints, a similar file to copy the style from, and its check. Read every diff that comes back.

5. **Prove it.** Run the whole check, not only the new tests. Use `crew check` if the repo has one set, with `--full` at the end of deep work. Use `crew:runner` if the output is long. If people can see or click the change, follow the `test-drive` skill.

6. **Review.** Send `crew:reviewer` the goal and the diff, without your reasoning, so that it judges the code and not the story. Fix what blocks, and the other findings you agree with, then run the check again. In deep mode, have the fixes reviewed too if they are more than a line or two: nobody has read them yet. Skip the review only for a trivial change.

Report what changed, the check and its result, and anything untested. Leave committing to `/crew:ship`, unless the user already asked for it.
