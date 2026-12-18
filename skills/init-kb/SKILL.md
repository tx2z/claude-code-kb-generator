---
name: init-kb
description: Build the knowledge base (docs/kb/) and .claude/kb-meta.json from the code
argument-hint: "[--dry-run]"
disable-model-invocation: true
---

Create `docs/kb/` from the real code. Use it when the knowledge base is missing or badly out of date; day-to-day changes go through `/update-kb`. `--dry-run` lists the pages that would be written and stops. Arguments: $ARGUMENTS.

## Layout

- `docs/kb/README.md`: how the knowledge base is organised plus a table "I need to understand..." / "Read this".
- `docs/kb/<area>.md`: one page per system, feature, integration or process.
- `.claude/kb-meta.json`: `lastCommitAnalyzed`, `lastUpdate`, and `mappings` (a list of `{ "glob": "...", "page": "<area>.md" }`) that `/update-kb` and `kb-status.sh` use.

## Rules

- Never commit, push or stage; git is read-only.
- Describe the current state only. Every claim cites a file path plus a symbol (function, target, section or heading name) that exists now, never a line number. Where code and docs disagree, report it, never guess. Never write secrets or personal data.
- Pages explain how the parts connect and which file owns what, and link to the owning file instead of restating its content. Each source path maps to one page.
- Each page opens with a line naming its source files, gets to the point and stays short (about 120 lines; split above that).

## Steps

1. Discover: the README, the source tree, build and config files, and any existing docs.
2. Plan: map each area to a page; show the page list and wait for approval.
3. Write the pages, then the README (every table row matches an existing file).
4. Write `.claude/kb-meta.json` with `lastCommitAnalyzed` = `git rev-parse HEAD`, today's date, and one mapping per source path pattern, none overlapping.
5. Check: cited paths exist, README links resolve, every page is in the mappings. If `.claude/hooks/kb-status.sh` exists, run it with `--check`.
6. Report: pages written and any doubt where code and docs disagree.
