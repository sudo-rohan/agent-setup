# shellcheck shell=bash disable=SC2034
# Everything from outside that this setup relies on, in the version it was last tested with.
# install.sh installs exactly these, and crew doctor says when something else is there. To move
# one: install the new one, try the part that uses it, run the tests, then change it here.

# The first version where opus and sonnet mean 5.6. It can also hold a plugin to one commit.
min_claude=2.1.354

# Ponytail runs hooks of its own in every session, so it is held to a commit that was read: its
# hooks start git and node, and go online for nothing. A tag could be moved, a commit can't.
ponytail_version=5.4.0
ponytail_commit=4b36f09c2754e7663f93afe1ee8b79b684e59356 # the release of that version

# crew graph reads graphify's answers, which another version may word in another way. Its own
# packages are held to those of that day.
graphify_version=0.9.130
graphify_day=2026-12-30

# crew:tester is told these commands word for word.
playwright_version=0.1.27
