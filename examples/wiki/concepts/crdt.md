---
title: CRDT
tags: [distributed-systems, crdt, consistency, collaboration, algorithms]
updated: 2026-09-07
sources: []
---

# CRDT — Conflict-free Replicated Data Type

A replicated data structure whose merge is deterministic, so replicas converge
without coordination. The escape hatch from [[cap-theorem]]: give up linearizability,
take **strong eventual consistency** instead — replicas that have received the same
set of operations are in the same state, regardless of delivery order or duplication.

## Two families

| | State-based (CvRDT) | Op-based (CmRDT) |
|---|---|---|
| Ships | The whole state | Individual operations |
| Merge | `merge(s1, s2)` — join on a semilattice | `apply(state, op)` |
| Merge must be | commutative, associative, **idempotent** | concurrent ops commute pairwise |
| Network requires | nothing — resend whole state anytime | **causal delivery**, exactly-once or idempotent ops |
| Bandwidth | heavy | light |

A third family, **delta-CRDTs**, is state-based but ships only the changed
join-irreducible fragment — the bandwidth of op-based with the network-tolerance of
state-based.

Op-based is cheap on the wire but incurs a debt: it needs causal delivery. A star
topology through a server that assigns a monotonic per-document sequence number buys
that for the price of an integer; going peer-to-peer would mean implementing causal
broadcast, a separate project in itself.

## What an operation must satisfy

1. **Concurrent operations commute.** If A ∥ B then
   `apply(apply(s,A),B) == apply(apply(s,B),A)`. In op-based CRDTs this *is*
   convergence. For list CRDTs it usually comes from a total order over globally
   unique operation ids, so every replica runs the same comparison and reaches the
   same position.
2. **Idempotence.** Applying twice equals applying once. Required because a
   reconnecting client resends its unacknowledged outbox blindly, without knowing
   which operations landed. Idempotence makes that safe with no bookkeeping.
3. **Causal readiness.** An operation that references another (an insert naming the
   item it follows, a delete naming its target) can only be integrated after that
   referent exists locally. A missing referent is an error, not a case to handle.

## Design principle: minimal operations

Anything not needed to compute the merge stays out of the operation. No index, no
wall-clock timestamp, no author display name. Metadata needed only for UI or
debugging — version vectors for labelling concurrency, for instance — must be kept
out of the merge path; letting it in is a real design error, because it makes the
merge depend on data the algorithm does not need.

## Positions by identity, never by index

The load-bearing idea of list CRDTs. An insert says "I go after *this item*", naming
it by immutable id, not "I go at position 7". Indices shift under concurrent edits;
identities do not.

Same reasoning applies to cursors: a cursor stored as a number visibly jumps when a
remote insert lands to its left. Store it as an anchor — the id of the item to its
left — and convert to an index at paint time.

The same trick carries **other people's** cursors, and there the payoff is sharper.
Broadcast a peer's cursor as two anchors (selection start and moving end) and resolve
both against the local document every time anything is painted. Nothing is
transformed: an edit before a remote caret moves it because the anchor's index moved,
not because a coordinate was patched. That removes the whole class of bug where a
remote caret drifts a character off after a concurrent insert.

Resolving at paint time also decides a case that has no obviously right answer — what
happens when you type *exactly* at someone else's caret. The anchor rule settles it
without a special case: the new character is inserted to the right of the item the peer
is anchored to, the peer's anchor is unchanged, so their caret stays to the *left* of
what you just typed. Both windows agree, and the editor's own selection mapping agrees
too (CodeMirror 6 leaves a cursor before text inserted at its position). Worth checking
against your editor rather than assuming: the guess that the peer's cursor gets pushed
along with the text is plausible, and wrong here.

Two failure modes are worth designing for up front. Anchor resolution should **skip a
peer it cannot place** rather than throw — the roster and the operation stream are
separate messages, so a peer briefly naming an item you have not received is a normal
state, not a broken invariant, and it corrects itself on that peer's next move.
Resolution should also **walk left through tombstones** when the anchored item was
deleted by someone else, which is the same fallback a local cursor needs.

## Tombstones

Deletion marks an item deleted rather than removing it. Removal would break every
later operation that references the item by identity, permanently. The consequence is
that state only grows; garbage-collecting tombstones safely requires knowing every
replica has seen the delete, which is its own hard problem.

This forces two coordinate systems that must never be confused: the **item index**
(includes tombstones, internal) and the **visible index** (what the user and the
editor see). Any function taking an index should say which one in its name or type.

## RGA — Replicated Growable Array

The classic list CRDT (Roh et al., 2011). Each item carries `id` (a Lamport timestamp plus
replica id), `originLeft` (the id of the item it was inserted after), content, and a
deleted flag. Ids are totally ordered by Lamport value first, replica string as
tiebreak — the tiebreak is arbitrary, but being *identically* arbitrary everywhere is
exactly what makes concurrent inserts converge.

Integration scans right from the origin past every item with a **greater** id and
stops at the first smaller one, so among concurrent inserts sharing an origin the
higher id ends up further left.

The Lamport clock does not order operations for delivery — the server's sequence
number does that. Lamport supplies only a deterministic tiebreak. This is why a
reconnecting client's operations may carry lower Lamport values than operations
already applied and still converge: RGA needs causal order, not Lamport order.

### Local operation vs remote integration

Every op-based CRDT has two entry points and conflating them is a classic bug. The
local path receives an *index* from the editor, resolves it to an *identity*, mints
an id, integrates optimistically (the user must never wait for a round trip), and
queues the operation for send. The remote path speaks only identity. The pure CRDT
core is the remote path plus index-mapping helpers.

### Known limitation: backward interleaving

RGA interleaves backward insertion runs. Forward typing chains each character's
`originLeft` to the previous character, so the run stays contiguous through a merge.
But characters repeatedly inserted at the *same* origin — cursor held still, e.g.
pressing Home and typing — all share one `originLeft`, and two such concurrent runs
interleave character by character. From a shared `X`, one replica inserting `HELLO`
at index 1 while another inserts `WORLD` at index 1 converges to `XDOLLRLOEWH` on
both.

Convergence holds; intention does not. Any scan-rule change that appears to fix it
breaks convergence elsewhere. The actual fix is a different list CRDT — Fugue
(Weidner & Kleppmann, 2023).

## Snapshots — loading without replaying

Rebuilding a document by replaying its operation log is quadratic: n integrations, each
scanning a list that grows under it. A **snapshot** is the materialized item array —
tombstones included, because they are still referenced as origins — stored alongside the
log at a known point, so a loading replica hydrates from it and replays only the
operations after it.

Three things about this are easy to get wrong.

**It doesn't reduce the total work, only who pays it.** Each snapshot is built from its
predecessor plus the operations since, so every operation is still integrated exactly
once server-side. What changes is that the cost is amortized into fixed-size slices paid
during editing, instead of being paid in full by every client on every load. Cutting the
total needs a different data structure, not a smaller snapshot interval.

**The win is compute, not bandwidth.** For a text CRDT, an item and an insert operation
carry nearly the same fields (id, origin, content), so a snapshot of an n-character
document is about the same size on the wire as the n operations that built it. Measured
on a 10,000-character document, both payloads were ~1.8 MB and the load went from 563 ms
to 41 ms — entirely from skipping integration. If a design's justification for snapshots
is "smaller payload", it is probably wrong about its own mechanism.

**A snapshot silently loses delete-operation identities.** An item records *that* it is a
tombstone, not the id of the delete that made it one. A replica hydrated from a snapshot
therefore has an incomplete deduplication set: a delete already reflected in the snapshot
is not recognized as seen, and gets applied again. This is safe *only* because setting a
tombstone flag is idempotent — the second application is a no-op. It is a good example of
an invariant (idempotence) that looks like a formality until a specific optimization
quietly depends on it. Where exactness matters, rebuild deduplication from the log rather
than the snapshot; the query only needs operation identity, so it can be narrowed to the
id columns and skip deserializing payloads entirely.

Related: a snapshot is a load accelerator, never an authority. If materializing one
throws — a peer sent something violating causal delivery — the correct response is to
skip the snapshot and keep serving from the log, not to fail the request.

## The outbox — at-least-once delivery for local edits

A client that edits while disconnected needs somewhere to keep operations the server has
not seen. That queue — the **outbox** — is persisted locally (IndexedDB in a browser) so
a reload during an outage doesn't lose edits the user already watched appear on screen.

**Resend everything, track nothing.** On reconnect the whole outbox goes back over the
wire without any attempt to work out what the server already has. This is the payoff of
the idempotence rule: applying an operation twice is a no-op, and the server deduplicates
on operation identity anyway. Exactly-once delivery here would add a failure mode and buy
nothing.

**"Acknowledged" is subtler than it looks.** The obvious rule — an operation leaves the
outbox when it comes back from the server carrying its assigned sequence number — has a
hole once snapshots exist. A snapshot records items, not the operations that produced
them (see above), so an operation the server accepted and then folded into a snapshot can
never be matched by id again. A *delete* is the sharp case: nothing in the snapshot
carries its id, so it would be resent on every future reconnect, silently deduplicated,
and never retired. The queue leaks forever.

The fix is to acknowledge on **effect** rather than identity: after a snapshot rebuilds
the document, a queued insert is settled if its item is present, and a queued delete is
settled if its target is a tombstone. This is sound for exactly the reason resending is
sound — an operation whose effect is already in the document is one whose reapplication
would change nothing.

⚠️ Effect matching is only valid against state that came *wholly* from the server. Run it
against a document that still holds the client's own unacknowledged edits and every one
of them looks settled, so the queue is dropped and the edits are lost. In practice: use
it on the snapshot path, and fall back to plain id matching when the server's response
carried no snapshot.

**An outbox stores operations, not a document.** Reload while still offline and the queue
survives, but the text does not: a queued operation can only be replayed against the
state it was created against, which does not arrive until the server responds. Restoring
the visible text through an outage as well needs a second, separate thing — a persisted
local snapshot of the document — and that is a different feature, worth stating as a
limitation rather than half-building.

## Presence is the opposite of the outbox

Cursor and selection broadcast looks like just another message type, but its durability
rules invert every choice the outbox makes, and the contrast is the clearest way to
remember either.

| | Operations (outbox) | Presence |
| --- | --- | --- |
| Lost connection | queue, resend everything | drop it |
| Persistence | append-only log, forever | memory only, never written |
| Reconnect | resend, dedupe on `(replica, lamport)` | send fresh, forget the old |
| Peer disconnects | their edits stay | their cursor is deleted |

The reason is that a stale operation is still true — it describes an edit that happened
and must eventually land — whereas a stale cursor is *false* by the time it could be
delivered. Queueing presence would spend durability machinery to deliver a lie. So a
cursor sent while offline is discarded, and peers are dropped from the roster at both
ends on disconnect: the server tells the remaining clients, and each client also clears
its own roster when its socket dies, so it doesn't leave frozen carets on screen for a
room it can no longer see.

One small design note that isn't obvious until two people collide: if peers get a colour
from a hash of their replica id, two people in the same document will eventually share
one, which is the single thing presence must never do. Hash to pick the *preferred*
palette slot, then linear-probe for one not already taken in that room. Assignment stays
stable per replica, and distinctness is guaranteed while any slot is free.

## Cost

No node ever observes global state, so global invariants ("balance never goes
negative") cannot be expressed. Systems needing those must pay for coordination —
see [[cap-theorem]] and [[acid]].

## Purity as a testing strategy

A CRDT implementation that imports nothing and performs no I/O can be tested by
spinning up ten simulated replicas in one process, feeding them permuted operation
streams, and asserting identical output. That in-process fuzzer is the main evidence
of correctness, and a single dependency on a logger, clock, or transport destroys it.
Worth treating as a hard architectural rule, not a style preference.

Invariants worth asserting directly: convergence, idempotence, commutativity of
concurrent operations, causal readiness, tombstone permanence (list length never
decreases), identity immutability, and cursor intention preservation.

Stated in prose the rule erodes silently; it can be enforced as a lint failure instead —
see the [Idem repo](https://github.com/knn3/Idem) for the esquery selector that rejects any bare-specifier import inside the
CRDT package, and for why the same block bans `Date` and `fetch` as globals.
