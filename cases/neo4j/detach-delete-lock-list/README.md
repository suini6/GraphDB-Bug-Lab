# Neo4j 2026.10 — Initial relationship lock collection cost in DETACH DELETE

## Case status

- Database: Neo4j
- Reported affected version: 2026.10
- Status: `reported`; proposed patch locally tested; upstream PR open as of 2026-11-30
- Source localization: identified bottleneck supported by the reporter's patch and local validation
- CVE: none assigned

## Summary

The original report describes severe resource consumption and loss of responsiveness when deleting a supernode. The follow-up PR isolates an avoidable cost in the initial relationship lock list construction. It does not establish that the identified cost is the sole cause of every reported hang.

## Reproduction and observations

The original fixture, deletion query, and observations are preserved in [issue #14036](https://github.com/neo4j/neo4j/issues/14036). Use only an isolated test instance with bounded resources. The reporter's follow-up PR records the following measurements for 300,000 relationships:

| Build | Elapsed time (s) |
|---|---:|
| Official image | 156.171 |
| Modified image | 2.234 |

![Elapsed time before and after the proposed Neo4j patch](figures/benchmark.svg)

*Figure: local measurements from PR #14037, shown on a common linear scale.*

These are indicative local measurements with different storage setups, not a controlled same-storage comparison. No new benchmark was run for this archive.

## Source localization

- [RelationshipLockHelper.java at the PR base](https://github.com/neo4j/neo4j/blob/2994b43b44f35bf6520bd2667ab181bb76a45585/community/record-storage-engine/src/main/java/org/neo4j/internal/recordstorage/RelationshipLockHelper.java)
- [Proposed implementation at PR head](https://github.com/suini6/neo4j/blob/87f339414d60db25fec5b4add0005ea9ea4498eb/community/record-storage-engine/src/main/java/org/neo4j/internal/recordstorage/RelationshipLockHelper.java)
- [PR #14037 changed files](https://github.com/neo4j/neo4j/pull/14037/files)

In `RelationshipLockHelper.lockMultipleRelationships`, initial collection invokes `SortedLockList.add` for relationship and neighboring chain IDs. Maintaining sorted order during every insertion can require repeatedly shifting list elements; the aggregate data movement can be quadratic in the worst case.

The proposed patch appends the initial IDs with `addUnsorted`, excludes null references, and sorts once before acquiring locks. It leaves subsequent dynamic insertion, removal, and rewind behavior unchanged.

The PR identifies and modifies this specific bottleneck. The original issue's GC and page-cache observations are not sufficient to establish a permanent stop-the-world state or a page-cache deadlock. Independent profiling and a controlled comparison remain necessary to quantify causality and the contribution of other bottlenecks.

![Relationship lock collection before and after the proposed patch](figures/lock-collection.svg)

*Figure: conceptual comparison of initial collection; the patch is not merged upstream.*

## Patch validation

According to the reporter's PR, the modified code compiled with Java 21, a deletion smoke test passed, a standalone randomized comparison passed 1,000 trials, and 96 concurrent delete transactions completed in a local stress run.

A focused [RelationshipLockHelperTest.java](https://github.com/suini6/neo4j/blob/87f339414d60db25fec5b4add0005ea9ea4498eb/community/record-storage-engine/src/test/java/org/neo4j/internal/recordstorage/RelationshipLockHelperTest.java) was added for ordering, null filtering, duplicates and dynamic insertion. The complete upstream Maven test suite was not run locally. No upstream acceptance or release fix has been established.

## Related reports and fixes

- [Original report #14036](https://github.com/neo4j/neo4j/issues/14036), reported by suini6 on 2026-11-10; open, labeled bug and team-kernel.
- [Proposed fix #14037](https://github.com/neo4j/neo4j/pull/14037), opened by suini6 on 2026-11-10; not merged.
- [Patch head](https://github.com/suini6/neo4j/commit/87f339414d60db25fec5b4add0005ea9ea4498eb)

No raw logs, independent profiler results, or new test executions are included. The case documents a reported source-localized performance bottleneck, not a confirmed CVE or independently verified complete fix.
