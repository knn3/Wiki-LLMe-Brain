# Log

Append-only. Newest entries at bottom. These are the entries behind the three sample
pages, shortened.

## [2026-08-23] auto | ACID compliance
- Created [[acid]]: the four guarantees, isolation levels and their anomalies, engine
  defaults, and how C here differs from C in CAP.

## [2026-08-23] auto | CAP theorem
- Created [[cap-theorem]]: the statement and proof sketch, where real stores land, PACELC.
- Linked it from [[acid]], where the two meanings of C are easy to confuse.

## [2026-08-23] auto | CRDT operations
- Created [[crdt]]: the two main families, what an operation must satisfy, RGA and its
  backward-interleaving limit.
- Linked it from [[acid]] and [[cap-theorem]].

## [2026-09-05] auto | Idem snapshots: three traps
- Updated [[crdt]] with a section on snapshots. They save compute, not bandwidth: both
  payloads measured about 1.8 MB while load time went from 563 ms to 41 ms.

## [2026-09-06] auto | Idem offline queue: what "acknowledged" means
- Updated [[crdt]] with a section on the outbox. Matching by id leaks forever once a
  snapshot has absorbed an operation, so acknowledge by effect instead.

## [2026-09-07] auto | Idem presence: anchors for other people's cursors
- Updated [[crdt]]: a stale operation is still true, a stale cursor is false, so presence
  reverses every durability choice the outbox makes.
