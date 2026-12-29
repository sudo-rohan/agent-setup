---
name: debug
description: Find the root cause of a bug before changing code. Use for any failing test, crash, wrong result, flaky behaviour or slowdown whose cause is not already obvious.
---

# Debug

Guessing feels fast and is usually slower. Don't change code until you can explain the failure.

1. **Reproduce it** with one command, the faster the better. If it is flaky, loop it until you know how often it fails. If you can't reproduce it, collect evidence and say so, because you can't confirm a fix without this.
2. **Read the whole error**, then find where the bad value first appears. Follow it back to its source. The line that crashes is often not the line that is wrong.
3. **Shrink it.** Cut the input, or use `git bisect`, until what is left must contain the cause. Compare it with a similar case that works.
4. **Test one idea at a time.** Say "I think X, because Y; if so, Z will happen", then check Z. If you are wrong, undo the change before trying the next idea.
5. **Fix the cause, not the symptom.** Write a test that fails because of the bug, fix it, and see the test pass. Then look for the same mistake elsewhere.
6. **Clean up** the logging you added, and run the full check.

After two failed fixes, stop. Your picture of the system is wrong, and a third guess won't help. Give `crew:architect` the reproduction, what you tried and what each attempt showed.

Report the cause, the evidence for it, the fix, and the test that guards it.
