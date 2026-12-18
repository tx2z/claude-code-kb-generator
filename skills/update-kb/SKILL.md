---
name: update-kb
description: Update the knowledge base (docs/kb/) from the changes since the last analysed commit
argument-hint: "[--dry-run]"
disable-model-invocation: true
---

Bring `docs/kb/` in line with the code changed since `lastCommitAnalyzed` in `.claude/kb-meta.json`. The knowledge base describes the current state only: no history, no "changed from X to Y". `--dry-run` prints the proposal of step 3 and edits nothing. Arguments: $ARGUMENTS.

Rules: never commit, push or stage (git is read-only here); every claim cites a path plus a symbol (function, target, section or heading name) that exists now, never a line number, read from the source before writing; pages explain how parts connect and which file owns what, and link to the owning file instead of restating its content; each source path maps to one page; a page that would outgrow about 120 lines is split, not grown.

1. Load `.claude/kb-meta.json`; if missing, stop and tell the operator to run `/init-kb`.
2. Changes: `git diff --name-status <lastCommitAnalyzed>..HEAD` and `git status --short -uall` (uncommitted changes count). A commit unknown to git: ask which one to start from.
3. Map and propose: match each changed path against every `glob` (all matches apply). Per page list the changed files and what is now wrong or missing; when nothing in the pages needs changing, skip step 4 and only move the bookmark (step 6). List unmatched paths separately and ask whether a page or mapping is needed. Show the proposal and wait for approval unless already given.
4. Edit only the stale parts of each affected page, update its sources line, drop deleted files instead of marking them deprecated, and update the README table if a page was added or its subject changed.
5. Check: cited paths and symbols still exist; every page in the mappings exists.
6. Bump metadata: `lastCommitAnalyzed` = `git rev-parse HEAD`, `lastUpdate` = today, new mappings added.
7. Report: pages updated and created, unmapped paths left, doubts. If `.claude/hooks/kb-status.sh` exists, run it with `--check`; the pages are current once the edits are committed.
