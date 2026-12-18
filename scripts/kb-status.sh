#!/usr/bin/env bash
# Knowledge base freshness: the single owner of the computation.
# Runs from the git top level of $CLAUDE_PROJECT_DIR (default: the current directory).
#
#   kb-status.sh           prints one state line, then details; exit 0 (exit 2 outside a git repository)
#   kb-status.sh --check   for CI, pre-push or Make: prints a message; exit 1 when invalid or stale
#   kb-status.sh --hook    for SessionStart: prints one nudge line when uninitialised or stale; always exit 0
#
# States:
#   none                no .claude/kb-meta.json and no code yet
#   uninitialised       no .claude/kb-meta.json but the project has code
#   invalid <reason>    kb-meta.json unreadable, or lastCommitAnalyzed is not a commit of this repository
#   ok                  no mapping is stale
#   stale <N>           N pages are stale; one line per page follows, pages and paths sorted:
#                       docs/kb/<page>: <path> <path> ...
#
# Over the range lastCommitAnalyzed..HEAD, a mapping {glob, page} of kb-meta.json is fine when no commit touches
# the glob, or when the newest commit touching docs/kb/<page> is the newest commit touching the glob or a
# descendant of it. Otherwise its page is stale and the listed paths are those of the glob changed in the range.
# A page with several mappings is stale when any of them is stale.
#
# "Has code": at least one commit touches a path outside docs/, .claude/, .github/, root markdown files and
# root dotfiles. A glob is evaluated by git as a `:(glob)` pathspec. Only committed changes count.
set -u

mode=""
case "${1:-}" in
  "") ;;
  --check|--hook) mode="$1" ;;
  *) echo "usage: kb-status.sh [--check|--hook]" >&2; exit 2 ;;
esac

leave() { [ "$mode" = "--hook" ] && exit 0; exit 2; }
cd "${CLAUDE_PROJECT_DIR:-.}" 2>/dev/null || leave
top="$(git rev-parse --show-toplevel 2>/dev/null)" || leave
cd "$top" || leave

compute() {
  local meta=.claude/kb-meta.json parsed last stale glob page code pagec
  if [ ! -f "$meta" ]; then
    if [ -n "$(git rev-list --max-count=1 HEAD -- . ':(exclude)docs' ':(exclude).claude' ':(exclude).github' \
        ':(exclude,glob)*.md' ':(exclude,glob).*' 2>/dev/null)" ]; then
      echo uninitialised
    else
      echo none
    fi
    return
  fi

  parsed="$(perl -MJSON::PP -e '
    local $/; my $m = decode_json(<STDIN>);
    print $m->{lastCommitAnalyzed} // "", "\n";
    print "$_->{glob}\t$_->{page}\n" for grep { defined $_->{glob} && length $_->{glob} && defined $_->{page} && length $_->{page} } @{ $m->{mappings} // [] };
  ' < "$meta" 2>/dev/null)" || { echo "invalid $meta is not valid JSON"; return; }

  last="$(printf '%s\n' "$parsed" | sed -n 1p)"
  if [ -z "$last" ] || ! git cat-file -e "$last^{commit}" 2>/dev/null; then
    echo "invalid lastCommitAnalyzed '${last}' is not a commit of this repository"
    return
  fi

  stale=""
  while IFS=$'\t' read -r glob page; do
    [ -n "$glob" ] || continue
    code="$(git rev-list --max-count=1 "$last..HEAD" -- ":(glob)$glob")"
    [ -n "$code" ] || continue
    pagec="$(git rev-list --max-count=1 "$last..HEAD" -- "docs/kb/$page")"
    if [ -n "$pagec" ] && git merge-base --is-ancestor "$code" "$pagec"; then continue; fi
    stale+="$(git diff --name-only "$last" HEAD -- ":(glob)$glob" | sed "s|^|docs/kb/$page	|")"$'\n'
  done < <(printf '%s\n' "$parsed" | sed 1d)

  if [ -z "${stale//$'\n'/}" ]; then echo ok; return; fi
  printf '%s' "$stale" | sed '/^$/d' | LC_ALL=C sort -u | awk -F'\t' '
    $1 != page { if (page != "") lines[n++] = line; page = $1; line = $1 ":" }
    { line = line " " $2 }
    END { lines[n++] = line; print "stale " n; for (i = 0; i < n; i++) print lines[i] }'
}

out="$(compute)"
state="$(printf '%s\n' "$out" | sed -n 1p)"

case "$mode" in
  "")
    printf '%s\n' "$out"
    ;;
  --hook)
    case "$state" in
      uninitialised) echo "Knowledge base not initialised: run /init-kb." ;;
      stale*) echo "Knowledge base has ${state#stale } stale page(s): run /update-kb." ;;
    esac
    exit 0
    ;;
  --check)
    case "$state" in
      none|uninitialised) echo "kb-check: no knowledge base yet" ;;
      ok) echo "kb-check: knowledge base is current" ;;
      invalid*) echo "kb-check: ${state#invalid }" >&2; exit 1 ;;
      *)
        echo "kb-check: ${state#stale } knowledge base page(s) behind the code:" >&2
        printf '%s\n' "$out" | sed 1d | head -20 | sed 's/^/  /' >&2
        [ "$(printf '%s\n' "$out" | sed 1d | wc -l)" -le 20 ] || echo "  ..." >&2
        echo "run /update-kb" >&2
        exit 1
        ;;
    esac
    ;;
esac
