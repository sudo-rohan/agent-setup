---
name: test-drive
description: Run the app and have crew:tester use what changed the way a customer would, then fix what breaks. Use after a change that people can see or click, or when the user asks to test the app, click through it, or check that it really works.
argument-hint: "[what to test; default: the current change]"
---

# Test drive

Scope: $ARGUMENTS

Tests check what the author thought of. A customer does everything else. This finds what only shows up when somebody uses the thing.

1. **List what a customer can touch.** Read the diff, both committed on this branch and not. Turn it into screens and controls: every button, field, link and message that the change affects. Include screens that reuse changed code (`crew graph affected <file>` finds them). Write the list in a customer's words, not in file names.

2. **Start the app** with the command in `CLAUDE.md`, in the background, and wait until it answers. Use local data and a test account. If it would charge a real card, send real messages or touch live data, stop and ask the user.

   Check that `playwright-cli` is there, and run `playwright-cli --version` to see whether it is allowed. Testers work in the background, where nobody can answer a permission question. If it is missing, tell the user about `~/.agent-setup/install.sh --browser` (`install.ps1` on Windows). If it is refused, ask the user to allow `Bash(playwright-cli *)`.

3. **Send `crew:tester`** the address, the login, what changed and the list. Leave out what you suspect and how the code works, because you want its eyes and not yours. Send **two at the same time with the same brief**, because each one notices things that the other walks past. Send a pair for each area if the change covers several, and give testers separate accounts if they would get in each other's way. Send one with `model: opus` instead of the pair for the last check before shipping, and whenever a mistake would be expensive, such as in payments, sign-in or personal data. It costs about ten times as much and misses far less.

4. **Check what comes back.** Merge the reports, then confirm each bug yourself before you fix it, since a tester can be wrong. Look at the table too: anything marked as not tried is still open, so send it back or say so. A tester that could not open the browser has tested nothing.

5. **Fix it so that it stays fixed.** For each real bug, first write a test that fails because of it, end to end if the project has such tests. Then fix it. Then have a new tester repeat the steps that failed, and the main job once more.

6. **Report** what was tried, what broke, what you fixed and what could not be tested. Stop the app if you started it. No bugs found means that nothing broke in what was tried. It doesn't mean there are none.

**No browser?** For a command line tool or an API, follow its own instructions as a new user would, then with wrong, missing and repeated input. For a phone app, use the simulator if this session has tools for it.
