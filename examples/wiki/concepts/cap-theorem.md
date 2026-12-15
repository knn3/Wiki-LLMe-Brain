---
title: CAP Theorem
tags: [distributed-systems, consistency, availability, databases, theory]
updated: 2026-08-23
sources: []
---

# CAP Theorem

Conjectured by Eric Brewer (1998, PODC keynote 2000), proved formally by Gilbert &
Lynch (2002).

## Statement

A distributed data store cannot provide all three simultaneously:

- **C — Consistency** = *linearizability*. Every read returns the most recent write;
  the system behaves as if there were a single copy. ⚠️ This is **not** ACID's C —
  see [[acid]]. Same letter, unrelated property.
- **A — Availability** = every request to a **non-failing** node receives a non-error
  response in bounded time. "Retry later" does not count.
- **P — Partition tolerance** = the system continues operating when the network
  arbitrarily drops or delays messages between nodes.

## Why "pick 2" is the wrong framing

The popular version. Misleading, because **P is not a choice**. Partitions happen —
cut cables, failed switches, a long GC pause that looks like a partition, a flapping
cloud AZ link. Only a single-node system escapes, and a single node is not
distributed.

The real statement: **when a partition occurs, you choose C or A.** The rest of the
time you get both.

A node on the minority side of a partition either answers (possibly with stale data →
¬C) or refuses to answer (→ ¬A). There is no third option.

### Proof sketch (Gilbert & Lynch)

Two nodes N1 and N2, partitioned. Write W lands on N1. Read R hits N2, which never
learned of W. If N2 responds (preserving A), it returns the pre-W value → not
linearizable (¬C). If N2 waits for N1, it never terminates → ¬A. ∎

## Where real systems land

| System | Choice | Behavior under partition |
|---|---|---|
| Postgres + synchronous replica | CP | Primary blocks commits, becomes unavailable |
| etcd / ZooKeeper / Consul | CP | Minority side refuses reads and writes (Raft/ZAB quorum) |
| MongoDB (default) | CP | Minority primary steps down, no writes accepted |
| Cassandra / DynamoDB | AP (tunable) | Both sides accept writes, reconcile afterwards |
| Riak | AP | Vector clocks; siblings surfaced for the app to resolve |
| CockroachDB | CP | Raft quorum |
| Spanner | CP | Quorum; redundant private WAN makes partitions rare rather than tolerable |

"Tunable" matters: Cassandra's per-query `R + W > N` buys strong reads on demand.
Consistency is a per-operation dial, not a system-wide label. The CAP label is too
coarse for design work — ask what happens to *this specific query* under partition,
not whether the database "is CP".

## PACELC — the useful refinement

Daniel Abadi, 2012. CAP says nothing about the overwhelming majority of time when
there is no partition, which is exactly where the latency budget lives.

> **If P** (partition) → trade **A** against **C**; **E**lse (normal operation) →
> trade **L**atency against **C**onsistency.

Consistency costs round trips even on a healthy network: a quorum write waits for
majority acknowledgement, i.e. cross-AZ or cross-region latency.

- Dynamo / Cassandra — **PA/EL**: available under partition, low latency normally.
- Spanner — **PC/EC**: consistent always, pays TrueTime commit-wait latency.

## Common misreadings

1. **"CA system"** is meaningless in a distributed setting. Single-node Postgres is
   only CA because it cannot be partitioned.
2. **CAP's C ≠ ACID's C.** CAP C is linearizability, a freshness guarantee. ACID C is
   "your declared constraints still hold". See [[acid]].
3. **CAP is binary and, in the formal proof, about a single register.** Real
   consistency is a spectrum: linearizable > sequential > causal > read-your-writes >
   eventual.
4. **CAP availability is absolute** — 100% of non-failing nodes respond. A "99.99%
   uptime" SLA is a different, much looser notion.

## The escape hatch: strong eventual consistency

CAP only forces the choice if you demand linearizability. Give that up and take
**strong eventual consistency** instead: replicas that have received the same set of
operations are in the same state, regardless of delivery order or duplication. That
yields AP with no conflict-resolution logic at all — the merge function is
deterministic. This is what [[crdt]]s provide.

The cost: no node ever observes global state, so global invariants ("balance never
goes negative") cannot be expressed. Systems that need such invariants must pay for
coordination, i.e. accept CP.
