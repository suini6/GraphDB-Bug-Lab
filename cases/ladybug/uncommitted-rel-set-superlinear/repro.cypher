// From https://github.com/LadybugDB/ladybug/issues/1654
// Run locally in an isolated fresh database. Run ONE variant per fixture.
// Setup:
CREATE NODE TABLE Person(id INT64, PRIMARY KEY(id));
CREATE REL TABLE KNOWS(FROM Person TO Person, since INT64);
CREATE (:Person {id: 1});
CREATE (:Person {id: 2});

// Variant A (control)
MATCH (a:Person {id: 1}), (b:Person {id: 2})
UNWIND range(1, 32000) AS i
CREATE (a)-[r:KNOWS {since: 2147483647}]->(b)
RETURN count(r);

// Variant B (affected; use a separate fresh database with the same setup)
// MATCH (a:Person {id: 1}), (b:Person {id: 2})
// UNWIND range(1, 32000) AS i
// CREATE (a)-[r:KNOWS]->(b)
// SET r.since = 2147483647
// RETURN count(r);
