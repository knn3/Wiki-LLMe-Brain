#!/usr/bin/env bash
# SessionStart hook for Claude Code: prints a short table of contents for the wiki,
# so a session in any repo knows which pages exist.
#
# Size: Claude Code caps plain hook output at 10,000 characters. Above that the model
# gets a file path and a preview of up to 2,000 characters instead of the output. This
# script stays far below the cap because its output is added to every session.
#
# Order: the "names only" warning comes first. If the output is ever cut, the end is
# what goes missing.
#
# Settings (environment variables):
#   WIKI_LLM_VAULT   the wiki folder (default: the wiki/ folder next to hooks/)
#   WIKI_CTX_BUDGET  the most bytes to print (default: 1950)

set -uo pipefail
export LC_ALL=C   # makes ${#var} count bytes; bytes >= characters, so this is safe

VAULT="${WIKI_LLM_VAULT:-$(dirname "${BASH_SOURCE[0]}")/../wiki}"
BUDGET="${WIKI_CTX_BUDGET:-1950}"

# No vault: print nothing. This runs in every repo and must never break a session.
VAULT="$(cd "$VAULT" 2>/dev/null && pwd)" || exit 0

# "folder: page-a, page-b" for the non-empty pages in one folder.
pages_in() {
  local names
  names=$(find "$VAULT/$1" -maxdepth 1 -name '*.md' -size +0 2>/dev/null \
    | sed 's|.*/||; s|\.md$||' | sort | paste -sd, - | sed 's/,/, /g')
  if [ -n "$names" ]; then printf '%s: %s\n' "$1" "$names"; fi
}

# Log titles, newest first. The "## " is optional because agents sometimes drop it.
titles_newest_first() {
  grep -E '^(## )?\[[0-9]{4}-[0-9]{2}-[0-9]{2}\]' "$VAULT/log.md" 2>/dev/null \
    | sed 's/^## //' | awk '{ t[NR] = $0 } END { for (i = NR; i > 0; i--) print t[i] }'
}

names=$(for folder in technologies concepts projects synthesis sources; do
  pages_in "$folder"
done)

out="=== WIKI: $VAULT
NAMES ONLY, not content. Do not answer from this list: it says a page exists, not
what the page claims. Read the file before citing it.
Full catalog: index.md. Full history: log.md.

${names:-(no pages yet)}"

# The names alone are too long: cut at a whole word and say so. An unmarked cut would
# read as "this is the whole wiki".
if [ "${#out}" -gt "$BUDGET" ]; then
  notice="[cut: read index.md for the rest]"
  room=$((BUDGET - ${#notice} - 2))
  [ "$room" -gt 0 ] || exit 0
  printf '%s\n%s\n' "$(printf '%s' "${out:0:$room}" | sed '$s/[^ ]*$//')" "$notice"
  exit 0
fi

# Spend what is left on log titles. Going newest to oldest and stopping when full keeps
# the cost tied to the budget, however long the log gets.
heading="

recent log (newest last):"
recent=""
while IFS= read -r title; do
  candidate="
$title$recent"
  [ $((${#out} + ${#heading} + ${#candidate} + 1)) -le "$BUDGET" ] || break
  recent="$candidate"
done < <(titles_newest_first)

if [ -n "$recent" ]; then out="$out$heading$recent"; fi
printf '%s\n' "$out"
