# Wiki-LLMe-Brain

A knowledge base that an LLM agent writes and maintains for me, plus a Claude Code
hook that tells every new session what is in it, whichever repo I am working in.

This repo is the reusable template: the agent's rules, the folder layout and the
hook. My own notes live in a private repo, so the `wiki/` folder here starts empty.
Since August 2026 the agent has logged more than 160 entries there, across 22 pages.
[`examples/wiki/`](examples/wiki/index.md) has three of those pages, lightly trimmed.

## Credit

The wiki pattern is Andrej Karpathy's
[LLM Wiki](https://gist.github.com/karpathy/442a6bf555914893e9891c11519de94f):
an agent compiles what you read into linked markdown pages and keeps them current,
instead of searching the raw sources again for every question. Read his text first.

## What I added

- **Context in every repo.** [`hooks/wiki-context.sh`](hooks/wiki-context.sh) runs
  when a session starts and injects a short table of contents: page names by folder
  and recent log titles.
- **Auto-logging rules.** [`CLAUDE.md`](CLAUDE.md) says which findings the agent
  should file without being asked, which to skip, and how to avoid duplicates.
- **A manual override.** Saying "log this" turns a background rule, which agents
  sometimes skip, into a direct request.
- **Tests.** [`tests/test-hook.sh`](tests/test-hook.sh) checks the hook on Linux and
  macOS for every push.

```mermaid
flowchart LR
  S[Session starts in any repo] --> H[wiki-context.sh]
  H -->|page names and log titles| A[Agent]
  A -->|opens the pages it needs| W[(wiki/)]
  A -->|files new findings| W
```

## What a session receives

This is the hook's real output for the sample wiki, with the path shortened:

```text
=== WIKI: /path/to/examples/wiki
NAMES ONLY, not content. Do not answer from this list: it says a page exists, not
what the page claims. Read the file before citing it.
Full catalog: index.md. Full history: log.md.

concepts: acid, cap-theorem, crdt

recent log (newest last):
[2026-08-23] auto | ACID compliance
[2026-08-23] auto | CAP theorem
[2026-08-23] auto | CRDT operations
[2026-09-05] auto | Idem snapshots: three traps
[2026-09-06] auto | Idem offline queue: what "acknowledged" means
[2026-09-07] auto | Idem presence: anchors for other people's cursors
```

To print it yourself, run
`WIKI_LLM_VAULT=examples/wiki hooks/wiki-context.sh`.

## The bug that shaped the hook

The first version injected the full index and the last eight log entries: 10,142
bytes. The agent only ever saw about the first 2,000 characters, and nothing failed
loudly. Claude Code caps hook output at 10,000 characters and swaps anything larger
for a short preview, so going slightly over the cap lost about 80% of the payload.

The current version sends names and titles only, and never more than 1,950 bytes. The
full story is in
[`docs/session-start-hook.md`](docs/session-start-hook.md).

## Set it up

1. Clone this repo, or copy its contents into a new one.
2. Edit `CLAUDE.md` to fit your subject. The `technologies/`, `concepts/` and
   `projects/` folders are tuned for learning software development.
3. Open your coding agent at the repo root, drop a source into `raw/`, and ask it to
   ingest the file.
4. To get the wiki's table of contents in every repo, merge
   [`hooks/settings.example.json`](hooks/settings.example.json) into
   `~/.claude/settings.json` and replace the two example paths with yours.
5. To have the agent file notes from every repo too, add
   [`hooks/global-claude-md.example.md`](hooks/global-claude-md.example.md) to
   `~/.claude/CLAUDE.md`, again with your path.

You can browse `wiki/` in Obsidian, but you don't have to. It is plain markdown. For
other agents, copy `CLAUDE.md` to the filename they load, such as `AGENTS.md` or
`GEMINI.md`. The hook is for Claude Code only.

## Known limits

- The hook sends names, not content. The agent still has to open a page to use it.
- New subagents don't receive the hook's output, so they need to be told to read
  `wiki/index.md` first.
- Auto-logging depends on the model. In a small test of three sessions, one model
  followed the rule and another skipped it.
- There is no search yet. The agent finds pages through `wiki/index.md`.
