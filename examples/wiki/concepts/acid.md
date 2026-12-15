---
title: ACID
tags: [databases, transactions, consistency, concurrency]
updated: 2026-08-23
sources: []
---

# ACID

Four guarantees a database transaction provides. A transaction is a group of
operations treated as one unit.

## Atomicity

All operations commit or none do. No half-applied transaction; a crash mid-way rolls
back to the prior state.

Mechanism: undo log / rollback segment. Postgres keeps old row versions and simply
never makes an aborted transaction's versions visible; MySQL InnoDB uses undo log
pages.

Atomicity is about all-or-nothing under failure — it says nothing about concurrency.
That is isolation's job.

## Consistency

A transaction moves the DB from one valid state to another, where "valid" means the
constraints you declared: PK, FK, UNIQUE, CHECK, NOT NULL, triggers.

The odd one out. A/I/D are properties the engine provides; C is mostly the
application's responsibility — the DB only enforces rules you declared. A transfer
that loses $50 is still "consistent" if no CHECK constraint forbids it.

⚠️ Not the same C as in the [[cap-theorem]], where C means linearizability. Same letter,
different property — a common source of confusion.

## Isolation

Concurrent transactions do not observe each other's partial work. The ideal is
serializable: the result matches *some* serial execution order.

Serializable is expensive, so engines offer weaker levels, each permitting specific
anomalies.

| Level | Dirty read | Non-repeatable read | Phantom read | Write skew |
|---|---|---|---|---|
| Read Uncommitted | allowed | allowed | allowed | allowed |
| Read Committed | prevented | allowed | allowed | allowed |
| Repeatable Read | prevented | prevented | allowed (SQL std) | allowed |
| Serializable | prevented | prevented | prevented | prevented |

### The anomalies

- **Dirty read** — reading uncommitted data that later rolls back.
- **Non-repeatable read** — the same row read twice within one transaction returns
  different values, because another transaction committed an UPDATE in between.
- **Phantom read** — the same query run twice returns a different *row set*, because
  another transaction committed an INSERT matching the WHERE clause.
- **Write skew** — two transactions read an overlapping set, each writes disjoint
  rows, each is valid alone, but together they violate an invariant. Classic case:
  two doctors both on call, each checks "at least one other is on call", both go off
  call. Snapshot isolation permits this; only true serializable prevents it.

### Engine-specific reality

Defaults differ from the SQL standard and from each other:

- **Postgres** — default Read Committed. Its "Repeatable Read" is snapshot isolation
  and does block phantoms, i.e. stronger than the standard requires. Its Serializable
  is SSI (Serializable Snapshot Isolation), which aborts transactions forming
  dangerous read-write dependency cycles — the application must retry on SQLSTATE
  `40001`.
- **MySQL InnoDB** — default Repeatable Read; blocks phantoms via next-key (gap)
  locking rather than SSI.
- **Oracle** — maximum real level is snapshot isolation despite the SERIALIZABLE
  keyword.

Isolation is the only one of the four with a cost dial tuned in daily practice. Most
production concurrency bugs live in the gap between "I assumed serializable" and
"the default is read committed".

## Durability

Once commit returns, the write survives crash or power loss.

Mechanism: **WAL** (write-ahead log). The log record hits disk *before* the data pages
are mutated. The log write is sequential and therefore fast; data pages are flushed
lazily; a crash replays the log.

Durability is a dial, not a boolean — it depends on `fsync` actually reaching stable
storage. Postgres `synchronous_commit=off` gives faster commits at the price of losing
the last few hundred milliseconds of committed work on crash. In a distributed system,
"durable" usually means replicated to N nodes before acknowledging.

## Contrast: BASE

The NoSQL-era alternative: **B**asically **A**vailable, **S**oft state, **E**ventual
consistency. Trades immediate correctness for availability and scale. CRDTs sit at the
strongest end of this position — no global transaction, always writable offline,
deterministic merge instead of coordination. See [[crdt]].

## ACID across nodes

ACID is single-node-shaped. Distributed atomicity requires either two-phase commit
(which blocks when the coordinator fails) or consensus (Raft/Paxos). That coordination
cost is the whole motivation for CRDTs: give up cross-replica transaction atomicity,
gain availability and partition tolerance, and merge deterministically instead.

WAL and an append-only CRDT operation log share a primitive — sequential append is the
durability mechanism, and materialized state is derived and rebuildable. The
difference: a WAL replays to one authoritative state, while an RGA log converges to
the same state from any delivery order.

## Modern nuance

"NoSQL means no ACID" is no longer true. MongoDB has multi-document transactions
(4.0+), DynamoDB has `TransactWriteItems`, Google Spanner provides external
consistency via TrueTime, FoundationDB is strict serializable. The real divide today
is the *latency and cost* of ACID, not its existence.
