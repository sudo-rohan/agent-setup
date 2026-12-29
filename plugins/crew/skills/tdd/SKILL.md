---
name: tdd
description: Write the test cases before the code. Use when adding behaviour or fixing a bug in code that has tests, or where tests are cheap to add. Not for throwaway scripts, styling or config.
---

# Test cases first

A test written after the code tends to confirm whatever the code does. A test written first says what it should do.

1. **List the cases.** Turn the requirement into test cases: one for each rule, plus its edges and its errors. Work out each expected value by hand from the requirement, never by running the code.
2. **Write all the tests** and run them. Each one should fail, for the reason you expect. A test that already passes, or fails on a typo, proves nothing yet.
3. **Write the code** that passes them.
4. **Tidy up** while the tests are green, then run them again.

Write the whole list before any code. Going one test at a time hides the full shape of the problem until late, and in our tests it caught fewer bugs.

What makes a test worth having:

- It checks what a caller can see, not how the code is arranged inside. It should survive a refactor.
- It uses real code. Mock only what is slow, random or outside your control.
- It fails if the behaviour breaks. When unsure, break the code on purpose and see.

For a bug, the first test reproduces the bug. Change a test only if it contradicts the requirement, and say so. Never skip or weaken one to get past a failure.
