# Ladybug 0.22.3 — Superlinear relationship CREATE + SET

## Case status

- Database: LadybugDB
- Affected release: v0.22.3
- Reported platform: Ubuntu 24.04.4 LTS (x86_64)
- Status: `reported`; upstream fix merged, maintained release not independently verified
- Source localization: upstream-confirmed through merged PR #1663
- CVE: none assigned

## Summary

Creating parallel relationships and then setting their properties within the same statement was substantially slower than creating the same properties inline. The upstream fix identifies a quadratic local relationship row lookup.

## Reproduction and observations

See [repro.cypher](repro.cypher). Run each variant on a separately initialized fresh database, not consecutively on the same fixture. These are the reported medians of three runs, not new measurements.

| Relationships | Inline CREATE (s) | CREATE + SET (s) |
|---:|---:|---:|
| 8,000 | 0.767 | 5.520 |
| 16,000 | 0.187 | 20.798 |
| 32,000 | 0.243 | 63.602 |
| 64,000 | 0.456 | >120 |

![Relationship write scaling, logarithmic time axis](figures/scaling.svg)

*Figure: reported measurements; the dashed segment marks a timeout lower bound, not an observed completion time.*

Expected: equivalent final graph contents with no pathological repeated row lookup. Observed: at 32,000 relationships the affected variant took approximately 262 times the inline variant. The original report includes equivalent Neo4j controls.

## Source-level root cause

**Confirmed by the merged upstream patch:** `LocalRelTable::update` and `LocalRelTable::delete_` invoke `LocalRelTable::findMatchingRow`. In the pre-fix implementation the helper sorts endpoint row lists, builds their intersection, and scans relationship IDs until the requested ID is found. Repeating the work for k local relationships can incur quadratic cost. This is an inefficient lookup, not an observed corrupt internal state.

- [Pre-fix source at PR base](https://github.com/LadybugDB/ladybug/blob/53a8f2aee82e87081c78dee93c495b294b9bac68/src/storage/local_storage/local_rel_table.cpp)
- [Merged implementation](https://github.com/LadybugDB/ladybug/blob/6584048c7cd9e4af6ae937db8be2d7c48a82588b/src/storage/local_storage/local_rel_table.cpp)
- [Upstream patch and explanation](https://github.com/LadybugDB/ladybug/pull/1663/files)

The fix derives the local row from the relationship offset and checks membership of the row in the already sorted endpoint lists by binary search. The PR explicitly notes remaining costs for erasure and committed relationship lookup; those are not claimed fixed here.

![Pre-fix and post-fix relationship lookup](figures/lookup-before-after.svg)

*Figure: conceptual comparison of the old lookup and the merged upstream patch.*

## Patch validation and regression tests

The upstream PR reports 44.1 s before and 0.24 s after its patch for 32,000 relationships between two nodes (separate from the reporter's benchmarks). It also reports 3,667/3,667 passing tests and adds [uncommitted_parallel_rels.test](https://github.com/LadybugDB/ladybug/blob/6584048c7cd9e4af6ae937db8be2d7c48a82588b/test/test_files/dml_rel/uncommitted_parallel_rels.test). Those correctness tests do not assert timing.

## Related reports and fixes

- [Original report #1654](https://github.com/LadybugDB/ladybug/issues/1654), reported by suini6 on 2026-11-19; closed as completed.
- [Fix PR #1663](https://github.com/LadybugDB/ladybug/pull/1663), merged 2026-11-21.
- [Merge commit](https://github.com/LadybugDB/ladybug/commit/6584048c7cd9e4af6ae937db8be2d7c48a82588b)

No separate claim of security impact or first fixed release is made. Raw benchmark logs are not included; all numbers are attributed to the linked public report or PR.
