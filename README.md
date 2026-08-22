# LLM Wiki — template

An empty scaffold for the [LLM Wiki pattern](llm-wiki-idea.md): a personal knowledge
base an LLM agent incrementally builds and maintains as a directory of interlinked
markdown files, instead of re-deriving answers from raw sources every query.

## Use it

1. Clone this repo (or copy its contents into a new one).
2. Open `wiki/` as an Obsidian vault (optional — the wiki is just markdown, Obsidian
   is one way to browse it).
3. Point a coding agent (Claude Code, Gemini CLI, Codex, etc.) at the repo root.
   `CLAUDE.md` already defines the ingest/query/lint/auto-log workflow — rename or
   duplicate it for other agents (`GEMINI.md`, `AGENTS.md`).
4. Edit `CLAUDE.md` to fit your actual domain — the categories in here
   (`technologies/`, `concepts/`, `projects/`) are tuned for tracking CS/software
   learning; swap them for whatever fits your subject.
5. Drop a source into `raw/` and tell the agent to ingest it.

Read [`llm-wiki-idea.md`](llm-wiki-idea.md) first for the full idea behind this.
