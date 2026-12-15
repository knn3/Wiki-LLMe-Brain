# LLM Wiki — CS / Software / Fullstack Dev Learning

This directory is a personal, LLM-maintained wiki for tracking CS/software/fullstack
development/technology learning: languages, frameworks, tools, patterns, algorithms,
and projects built along the way. You (Claude) own the `wiki/` layer entirely — you
create pages, update them as new sources arrive, maintain cross-references, and keep
things consistent. The human curates sources, directs analysis, and asks questions.

Full background on the pattern: Andrej Karpathy's [LLM Wiki](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f).

## Layout

```
raw/                  # immutable source docs — never edit these, only read
  assets/             # downloaded images from web clips
wiki/
  index.md            # catalog of every wiki page — READ THIS FIRST on any query
  log.md              # append-only chronological record of ingests/queries/lints
  technologies/       # languages, frameworks, tools, libraries — one page each
  concepts/           # patterns, algorithms, architecture, theory — one page each
  projects/           # personal projects — what was built, what was learned
  sources/            # one summary page per ingested source, links back to raw/
  synthesis/          # cross-cutting notes, comparisons, filed query answers
```

## Page conventions

- Every wiki page starts with YAML frontmatter:
  ```yaml
  ---
  title: <Page Title>
  tags: [tag1, tag2]
  updated: YYYY-MM-DD
  sources: [source-slug-1, source-slug-2]
  ---
  ```
- Use Obsidian wikilinks `[[page-name]]` for cross-references, not raw markdown links,
  so the graph view and backlinks work.
- Keep technology/concept pages synthesized, not just a list of quotes — integrate new
  info into existing prose, note contradictions or version-specific caveats explicitly
  (e.g. `⚠️ Behavior changed in React 19 — see [[react-19-changes]]`, written as
  literal wikilink syntax only when that target page actually exists — otherwise
  describe the caveat in prose so Obsidian doesn't offer to create an empty stub).
- `projects/` pages track what was built, tech stack used, problems hit, and link out
  to the `technologies/`/`concepts/` pages that applied.
- Filenames: kebab-case, matching the frontmatter title.

## Workflows

### Ingest (default: one source at a time, stay involved)
1. Read the new file in `raw/`.
2. Discuss key takeaways with the user before writing anything.
3. Write `wiki/sources/<slug>.md` — a summary page linking back to the raw file.
4. Update or create relevant `wiki/technologies/`, `wiki/concepts/`, and
   `wiki/projects/` pages — integrate the new info, don't just append. A single
   source may touch 10-15 pages.
5. Update `wiki/index.md` with the new/changed pages.
6. Append an entry to `wiki/log.md`:
   `## [YYYY-MM-DD] ingest | <Source Title>` followed by a short bullet list of what
   changed (pages created/updated).

If the user asks to batch-ingest multiple sources with less supervision, do so, but
still update index/log per source and flag anything surprising.

### Query
1. Read `wiki/index.md` first to find relevant pages.
2. Drill into those pages (and their linked pages) for detail.
3. Synthesize an answer with citations to specific wiki pages / sources.
4. Offer to file the answer back into the wiki (usually `wiki/synthesis/`) if it's
   valuable — comparisons, analyses, discovered connections should compound in the
   wiki, not vanish into chat history. Update index.md and log.md if filed
   (`## [YYYY-MM-DD] query | <question>`).

### Lint (run when asked, e.g. "lint the wiki")
Check for and report:
- Contradictions between pages (e.g. stale API/version info)
- Stale claims superseded by newer sources
- Orphan pages with no inbound links
- Technologies/concepts mentioned repeatedly but lacking their own page
- Missing cross-references between related pages
- Gaps that could be filled with a web search
Suggest next sources/questions to close gaps. Append a `## [YYYY-MM-DD] lint | ...`
entry to `log.md` summarizing findings, even if no fixes were applied yet.

### Auto-log (runs continuously, no request needed)
Unlike ingest/query/lint above (which run when asked), this one is passive: watch
every conversation in this project for substantive content and file it without
being asked. Judge each exchange, don't log everything.

This file only loads in sessions started in this directory. To file findings from
other repos too, add the rule in `hooks/global-claude-md.example.md` to your global
`~/.claude/CLAUDE.md`, and install the hook in `hooks/` so those sessions can see which
pages exist (see Notes).

**File it when**, concretely:
- New technical fact ("Postgres EXPLAIN ANALYZE shows actual vs planned rows")
- A decision + why ("picked Zustand over Redux — less boilerplate, no middleware need")
- A debugging insight ("CORS error was a preflight OPTIONS 404, not a header issue")
- A tradeoff/comparison discussed in depth (not a one-liner)
- A resource read/discussed substantively (not just linked)

**Skip:**
- One-off syntax lookups, answered and done
- Small talk, clarifying questions
- Meta discussion about the wiki system itself (like this list)

Test: would future-you search the wiki to find this again? If no, skip.

**How to file:**
1. Prefer integrating into the relevant existing `technologies/`/`concepts/`/
   `projects/` page over dumping a new page — check `index.md` first.
2. If nothing existing fits, create a dated note in `wiki/synthesis/` instead.
3. Update `index.md` if a page was created or newly cross-referenced.
4. Append `## [YYYY-MM-DD] auto | <short topic>` to `log.md`. Keep the `## ` prefix, so
   the log stays searchable by heading.
5. Mention in one line to the user what got filed and where — don't ask permission
   first, but stay visible.

Don't re-file the same fact twice — check if a page already covers it before writing.

**Explicit override.** If the user says "log this" / "file this" / "add to wiki" /
"remember this in the wiki", that is a direct command, not a judgement call. Skip the
"is this substantive?" test and file it immediately using the steps above. The passive
rule is a background instruction, and agents sometimes skip those silently; a direct
request is followed much more reliably.

## Notes

- No search tooling yet — `index.md` is the index. Revisit (e.g. qmd,
  github.com/tobi/qmd) if the wiki grows past ~100 sources and index.md stops being
  enough.
- Context in other repos arrives through a hook, not by reading this file.
  `hooks/wiki-context.sh` injects page names and recent log titles when a session
  starts. Two limits (details in `docs/session-start-hook.md`):
  - *Names, never content.* Open a page before citing it. Outside this repo, that read
    needs the folder access shown in `hooks/settings.example.json`.
  - *Not in new subagents.* They inherit the filing rules but not the hook's output. If
    you spawn one that may file to the wiki, tell it to read `wiki/index.md` first.
- `log.md` rotation: when it passes about 60 KB, move older entries to
  `wiki/log-archive-YYYY-MM.md` and keep the live file recent.
- The Obsidian vault root is `wiki/`, not the repo root — `raw/` sits outside the
  vault on purpose (sources aren't meant to be browsed/edited in Obsidian, only read
  by agents). Attachment folder is `wiki/assets/`.
- Wikilinks to pages that don't exist yet are fine and expected (that's what lint's
  "concepts mentioned but lacking a page" check is for) — but if Obsidian auto-creates
  an empty stub file for one (happens when a link is clicked in the graph view), check
  for stray empty `.md` files occasionally and either flesh them out or delete them —
  don't leave silent empty pages sitting in the wiki.
- Image/PDF handling not set up yet — sources are text/web-clip only for now.
- This wiki is model-agnostic — any agent with file read/write access to this dir
  can maintain it. `CLAUDE.md` is Claude Code's auto-load convention specifically;
  other agents use their own filename (Gemini CLI: `GEMINI.md`, Codex: `AGENTS.md`).
  If running a different agent against this same wiki, either give it equivalent
  instructions (duplicate/rename this file) or paste this file's content in
  manually — otherwise it won't know these conventions and may break wikilink/
  frontmatter consistency.
- This file should evolve. If a convention here stops fitting, update this file too.
