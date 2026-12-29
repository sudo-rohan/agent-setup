---
name: tdd
description: Test-first development. Use when adding behaviour or fixing a bug in code that has tests, or where a test is cheap to add. Not for throwaway scripts, styling or config.
---

# Test first

A test written after the code tends to confirm whatever the code does. A test written first says what it should do.

Work in thin slices, one behaviour at a time:

1. **Red.** Write one test for the next behaviour, through the public interface. Run it and watch it fail for the reason you expect. A test that passes straight away, or fails on a typo, proves nothing yet.
2. **Green.** Write the least code that passes. Run it.
3. **Tidy.** Clean up while the tests are green, then run them again.

What makes a test worth having:

- It checks what a caller can see, not how the code is arranged inside. It should survive a refactor.
- Its expected value comes from the requirement, never copied from the output.
- It uses real code. Mock only what is slow, random or outside your control.
- It breaks if the behaviour breaks. When unsure, break the code on purpose and see.

For a bug, the first test reproduces the bug. Never edit a test only to make it pass. If the test is wrong, say why before you change it.
