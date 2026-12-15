# The SessionStart hook: what broke and how I fixed it

Tested with Claude Code on August 23, 2026.

## Why a hook

The agent was filing notes into the wiki from every repo, but nothing came back out.
A session in another project had no idea the wiki held anything relevant.

A line in `CLAUDE.md` such as "read the wiki index first" was not enough. It is a
background instruction, and agents sometimes skip those without saying so. A
`SessionStart` hook removes that choice, because Claude Code runs it and adds its
output to the context before the first prompt.

## What went wrong

Version 1 printed the full `index.md` and the last eight log entries, 10,142 bytes in
total. In a live session in another repo, the agent reported seeing only a preview.

To find the cut, I compared what the agent could see with byte offsets in the payload:

| Index line | Ends at byte | Reached the agent |
| --- | --- | --- |
| `cap-theorem` | 1,785 | Yes |
| `crdt` | 1,992 | Yes |
| `agent-directive-compliance` | 2,297 | No |

Everything after that point was missing, including all the log entries.

The warning "don't cite a page you haven't opened" was in the footer, so it was cut
too. The first test session then stated a page's claim as fact from its one-line index
entry, which is exactly what the warning was there to prevent.

## The cause

I first read this as a fixed 2,048-byte limit on hook output. The
[hooks reference](https://code.claude.com/docs/en/hooks) describes something
different:

- Plain hook output is capped at 10,000 characters.
- Output over the cap is saved to a file. The agent gets the file path and a preview
  of up to 2,000 characters.

That fits the measurements. Version 1 was just over the cap, so the agent received the
preview instead of the payload. Testing one payload size could not tell a small cap from
a preview shown after a larger one. A second probe at about 5 KB would have.

## The fix

- **Send less.** Page names and log titles only. The payload measured 1,173 bytes.
- **Put the rules first.** If output is ever cut again, the end is what goes missing.
- **Fill a budget.** The oldest log titles are dropped until the payload fits.
- **Mark any cut.** A silent cut would read as "this is the whole wiki".
- **Fail quietly.** If the vault is missing, the hook prints nothing and exits 0, so it
  can't break a session in an unrelated repo.

The budget is 1,950 bytes, far below the real cap. I kept it small because the output
is added to every session, and names are enough for the agent to know what to open.

## What I checked in August 2026

| Check | Result |
| --- | --- |
| Header, folder names and log titles are present | Pass |
| Payload size | 1,173 bytes |
| Vault path that doesn't exist | No output, exit 0 |
| `settings.json` is still valid, with existing keys intact | Pass |
| Live session in an unrelated repo | Payload arrived in full |

## What I fixed in December 2026

Almost four months of real use showed three more problems:

- **Missing log entries.** The hook looked for titles starting with `## [date]`. The agent
  had dropped the `## ` on 80 of 173 entries, so the hook skipped them without a word. It
  now accepts both forms.
- **Cost grew with the log.** The hook started with every title and dropped the oldest one
  at a time, launching several processes per step. It now goes from newest to oldest and
  stops when the budget is full. On my log, CPU time fell from about 0.6 s to under 0.1 s.
- **The cut notice broke the budget.** It was added after cutting to the limit, and the cut
  could split a page name. The notice now fits inside the budget and the cut falls between
  words.

[`tests/test-hook.sh`](../tests/test-hook.sh) covers all three.

## Two things I learned afterwards

**Seeing a page name doesn't mean the agent can open it.** From another repo, reading
the page was denied. Adding the wiki folder to `permissions.additionalDirectories`
brought it into scope. See
[`hooks/settings.example.json`](../hooks/settings.example.json).

**New subagents don't get the hook's output.** They inherit `CLAUDE.md`, so they know
they should file notes, but they can't see which pages already exist. Tell them to read
`wiki/index.md` first.
