#!/usr/bin/env bash
# Tests for hooks/wiki-context.sh. Needs only bash and standard tools.
# Run from anywhere: bash tests/test-hook.sh

set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOOK="$ROOT/hooks/wiki-context.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
unset WIKI_LLM_VAULT WIKI_CTX_BUDGET
failures=0

check() { # check "name" command...
  local name="$1"; shift
  if "$@"; then echo "ok    $name"; else echo "FAIL  $name"; failures=$((failures + 1)); fi
}
run_hook() { WIKI_LLM_VAULT="$1" bash "$HOOK"; }
bytes() { printf '%s\n' "$1" | wc -c | tr -d ' '; }
has() { printf '%s\n' "$1" | grep -qF -- "$2"; }
lacks() { ! has "$1" "$2"; }
new_vault() { mkdir -p "$TMP/$1/concepts"; echo "$TMP/$1"; }

# Sample wiki
out="$(run_hook "$ROOT/examples/wiki")"
check "lists the sample pages" has "$out" "concepts: acid, cap-theorem, crdt"
check "shows the newest log title" has "$out" "[2026-09-07] auto | Idem presence"
check "puts the warning before the page names" \
  test "$(printf '%s\n' "$out" | sed -n '2s/,.*//p')" = "NAMES ONLY"

# Vault that doesn't exist
out="$(run_hook "$TMP/missing")"; status=$?
check "missing vault: exits 0" test "$status" -eq 0
check "missing vault: prints nothing" test -z "$out"

# A log far too long for the budget, with non-ASCII titles and both heading styles
vault="$(new_vault long-log)"
echo page > "$vault/concepts/real-page.md"
: > "$vault/concepts/empty-stub.md"
for i in $(seq 1001 1400); do
  if [ $((i % 2)) -eq 0 ]; then prefix="## "; else prefix=""; fi
  printf '%s[2026-01-01] auto | Entry %s — naïve café\n- detail\n\n' "$prefix" "$i"
done > "$vault/log.md"
out="$(run_hook "$vault")"
check "long log: stays within 1,950 bytes" test "$(bytes "$out")" -le 1950
check "long log: uses most of the budget" test "$(bytes "$out")" -gt 1800
check "long log: keeps the newest title" has "$out" "Entry 1400"
check "long log: keeps titles without '## '" has "$out" "Entry 1399"
check "long log: drops the oldest title" lacks "$out" "Entry 1001"
check "long log: newest title is last" \
  test "$(printf '%s\n' "$out" | tail -1 | grep -c 'Entry 1400')" -eq 1
check "skips empty pages" lacks "$out" "empty-stub"

# More page names than fit
vault="$(new_vault many-pages)"
for i in $(seq 1001 1300); do echo page > "$vault/concepts/page-$i-end.md"; done
out="$(run_hook "$vault")"
check "many pages: stays within 1,950 bytes" test "$(bytes "$out")" -le 1950
check "many pages: marks the cut" has "$out" "[cut: read index.md for the rest]"
check "many pages: never shows part of a page name" \
  test -z "$(printf '%s\n' "$out" | sed -n 's/^concepts: //p' | tr -d ' ' | tr ',' '\n' \
    | grep -vE '^(page-[0-9]{4}-end)?$')"

# Files people copy or click
check "settings.example.json is valid JSON" \
  python3 -c 'import json, sys; json.load(open(sys.argv[1]))' "$ROOT/hooks/settings.example.json"
broken=""
for doc in README.md docs/session-start-hook.md; do
  while IFS= read -r link; do
    [ -e "$ROOT/$(dirname "$doc")/$link" ] || broken="$broken $doc:$link"
  done < <(grep -oE '\]\([^)]+\)' "$ROOT/$doc" | sed 's/^](//; s/)$//; s/#.*//' \
    | grep -vE '^(https?:|$)')
done
check "links between files work${broken:+ (broken:$broken)}" test -z "$broken"

echo
if [ "$failures" -gt 0 ]; then echo "$failures failed"; exit 1; fi
echo "all passed"
