# claude-code-kb-generator

A Claude Code plugin that builds a small knowledge base in your repository: plain markdown pages that agents read instead of re-reading the code. It also tells you when the pages fall behind the code.

I keep one page per system, feature, integration or process. Each page names its source files and the symbols in them, so an agent can answer "how does billing work?" from one short file and then open only the code it needs.

## What it creates

```
docs/kb/README.md
docs/kb/billing.md
docs/kb/customers.md
docs/kb/auth.md
.claude/kb-meta.json
```

`docs/kb/README.md` is the entry point, a table of questions and pages (an invoicing SaaS for small businesses as the example):

```markdown
| I need to understand... | Read this |
|---|---|
| How invoices are created, numbered and sent | [billing.md](billing.md) |
| How customer accounts, plans and payment methods are modelled | [customers.md](customers.md) |
| How customers sign in and which roles exist | [auth.md](auth.md) |
```

`.claude/kb-meta.json` records the last analysed commit and which source paths belong to which page:

```json
{
  "lastCommitAnalyzed": "3f9c2a1d0e5b7a64c8d1e2f3a4b5c6d7e8f90123",
  "lastUpdate": "2026-12-18",
  "mappings": [
    { "glob": "src/billing/**", "page": "billing.md" },
    { "glob": "src/customers/**", "page": "customers.md" },
    { "glob": "src/auth/**", "page": "auth.md" }
  ]
}
```

Pages describe the current state only, cite a file path plus a symbol (for example `src/billing/invoice-service.ts`, `createInvoice`) and never a line number, link to the owning file instead of restating it, and are split when they pass about 120 lines.

## Install

### A. As a plugin

```
/plugin marketplace add tx2z/claude-code-kb-generator
/plugin install kb-generator@claude-code-kb-generator
```

The skills appear namespaced as `/kb-generator:init-kb` and `/kb-generator:update-kb`. The plugin also registers the SessionStart hook.

### B. Manual copy

Copy the skills and the script into your project, then register the hook:

```
cp -R skills/init-kb skills/update-kb /path/to/project/.claude/skills/
mkdir -p /path/to/project/.claude/hooks
cp scripts/kb-status.sh /path/to/project/.claude/hooks/
```

Add this to `.claude/settings.json`:

```json
{
  "hooks": {
    "SessionStart": [
      {
        "hooks": [
          { "type": "command", "command": "\"$CLAUDE_PROJECT_DIR\"/.claude/hooks/kb-status.sh --hook" }
        ]
      }
    ]
  }
}
```

The skills are then `/init-kb` and `/update-kb`. Plugin, skill and hook formats are in the [Claude Code docs](https://code.claude.com/docs).

## Usage

- `/init-kb` reads the README, the source tree, build and config files and existing docs, proposes a page list, and after I approve it writes the pages, the README table and `kb-meta.json`.
- `/update-kb` reads the changes since `lastCommitAnalyzed`, proposes which pages need edits, and after approval edits only the stale parts and moves the bookmark.
- `--dry-run` on either skill prints the plan and writes nothing.

The skills never commit, push or stage. I run them myself, or the agent runs them when `CLAUDE.md` asks it to, for example: "When a feature is done, before you push, run /update-kb."

## Freshness

`scripts/kb-status.sh` is the single owner of the computation. It prints one of these states:

| State | Meaning |
|---|---|
| `none` | no `kb-meta.json` and no code yet |
| `uninitialised` | no `kb-meta.json`, but the project has code |
| `invalid <reason>` | `kb-meta.json` is unreadable or `lastCommitAnalyzed` is not a commit of this repository |
| `ok` | no page is behind |
| `stale <N>` | N pages are behind; one `docs/kb/<page>: <paths>` line follows for each |

A mapping is fine when no commit since the bookmark touches its glob, or when the newest commit touching `docs/kb/<page>` is the newest commit touching the glob or a descendant of it. Otherwise the page is stale. Only committed changes count.

Modes:

- no flag: prints the state and details; exit 0 (exit 2 outside a git repository).
- `--check`: a gate for CI, pre-push or Make; exit 0 for none, uninitialised and ok, exit 1 for invalid or stale (up to 20 stale lines, then "run /update-kb").
- `--hook`: a nudge for SessionStart; prints one line only when uninitialised or stale, otherwise nothing; always exit 0.

For a gate, keep a copy of the script in the repository (the manual install puts it in `.claude/hooks/`; with the plugin install, copy `scripts/kb-status.sh` there too). Make example:

```make
kb-check:
	.claude/hooks/kb-status.sh --check
```

`tests/kb-status.sh` walks the script through every state in a throwaway repository.

## Requirements

Claude Code, git, bash (3.2 or newer) and perl with the core `JSON::PP` module.

## License

MIT, see [LICENSE](LICENSE).
