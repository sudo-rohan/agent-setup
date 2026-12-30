#!/usr/bin/env bash
# Runs before a compaction. What it prints is added to the summary's instructions.
# Without it, details that were only seen in command output are lost. A shorter
# note worked only about half the time, so measure before trimming this one.
cat >/dev/null
cat <<'EOF'
The summary must also hold everything below, because nobody can look it up later:
- every rule about how to work and everything the user said not to do, in the user's own words
- decisions with their reasons, and what was tried and why it failed
- exact file paths, line numbers, names, ports and figures
- results that were only seen in command output. Copy them in full, command by command, with every row and every figure. Do not shorten them to examples, totals or "the rest was fine". Only if one output is longer than about 100 lines, keep the lines that matter and give the exact command that prints it again
- for anything that changed, the latest value
- what is done, what is in progress and what is not started
EOF
