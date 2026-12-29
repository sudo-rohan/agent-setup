
## Questions about the whole codebase

This repo is large enough for `crew graph`, which answers from a map of the code. Run it yourself with Bash, because the answers are short:

- `crew graph affected <file> --depth 3`: every file that imports it, directly or through others, grouped by distance. This also shows which tests to run
- `crew graph cycles`: circular imports, leaving out type-only ones
- `crew graph hubs`: the most connected code, for finding your way around
- `crew graph chain <from> <to>`: how one function reaches another

The first two read the import statements themselves and refresh when files change, so use the answer as it is. The last two follow function calls, and miss those made in tests and top-level code: never conclude from them that something is unused or untested.

To find a definition, a caller or a direct import, search instead. It is as accurate and costs less. You don't need the graphify skill for any of this.
