#!/usr/bin/env bash
# Walks scripts/kb-status.sh through every state in a throwaway repository.
set -eu
script="$(cd "$(dirname "$0")/.." && pwd)/scripts/kb-status.sh"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT
cd "$tmp"
git init -q . && git config user.email t@t && git config user.name t
fail=0
expect() { # <label> <state prefix> <check exit> <hook output>
  local out rc=0 hook
  out="$("$script" | sed -n 1p)"; "$script" --check >/dev/null 2>&1 || rc=$?
  hook="$("$script" --hook)"
  if [ "${out#"$2"}" != "$out" ] && [ "$rc" = "$3" ] && [ "$hook" = "$4" ]; then echo "ok   $1"
  else echo "FAIL $1: state='$out' check=$rc hook='$hook'"; fail=1; fi
}
commit() { git add -A && git commit -qm "$1"; }

echo "# shop" > README.md; commit docs
expect none none 0 ""
mkdir -p src/invoicing; echo a > src/invoicing/invoice-service.ts; commit code
expect uninitialised uninitialised 0 "Knowledge base not initialised: run /init-kb."
mkdir -p .claude docs/kb; echo "{ bad" > .claude/kb-meta.json; commit meta
expect "invalid JSON" invalid 1 ""
printf '{"lastCommitAnalyzed":"deadbeef","mappings":[]}' > .claude/kb-meta.json; commit meta
expect "unknown commit" invalid 1 ""
head="$(git rev-parse HEAD)"
printf '{"lastCommitAnalyzed":"%s","mappings":[{"glob":"src/invoicing/**","page":"invoicing.md"}]}' "$head" > .claude/kb-meta.json
echo p > docs/kb/invoicing.md; commit kb
expect ok ok 0 ""
echo b >> src/invoicing/invoice-service.ts; commit change
expect stale "stale 1" 1 "Knowledge base has 1 stale page(s): run /update-kb."
echo q >> docs/kb/invoicing.md; commit page
expect "ok again" ok 0 ""
exit $fail
