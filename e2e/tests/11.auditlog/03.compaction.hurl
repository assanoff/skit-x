# =============================================================================
# audit trail · compaction thins the long histories and leaves the rest
#
# Source: the config help of skit-x: "the POST /auditlog/compact admin endpoint
# ... thinning over models above COMPACT_THRESHOLD" (defaults of the stand:
# threshold 100 versions, keep the most recent 20, thin the older ones by a
# factor of 4). The route is not in docs/swagger.yaml (a question). The exact
# thinning rule is not specified; the test pins what the help promises: the 20
# most recent versions stay, the old ones are fewer, short histories are not
# touched, and a second run finds nothing to do.
#
# The history of one model with 150 versions (above the threshold) and of one
# with 5 (below it) is seeded in the table: 150 real updates would trigger the
# inline compaction on the way (every 100 versions).
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "raw",
  "sql": "INSERT INTO audit_log (model_type, model_id, version, payload) SELECT 'widget', 'seed-long', v, jsonb_build_object('name', 'v' || v) FROM generate_series(1, 150) AS v UNION ALL SELECT 'widget', 'seed-short', v, jsonb_build_object('name', 'v' || v) FROM generate_series(1, 5) AS v"
}
HTTP 200
[Asserts]
jsonpath "$.rows_affected" == 155

POST http://{{host}}/auditlog/compact
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.models" == 1
jsonpath "$.deleted" > 0
jsonpath "$.deleted" < 130

# The long history: the latest and the 20 most recent versions are all there,
# the old part is thinned.
QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS total,
       count(*) FILTER (WHERE version > 130) AS recent,
       max(version) AS latest
FROM audit_log WHERE model_id = 'seed-long'
```
HTTP 200
[Asserts]
jsonpath "$[0].recent" == 20
jsonpath "$[0].latest" == 150
jsonpath "$[0].total" > 20
jsonpath "$[0].total" < 150

# The short history is untouched.
QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS total FROM audit_log WHERE model_id = 'seed-short'
```
HTTP 200
[Asserts]
jsonpath "$[0].total" == 5

# The thinned history is still readable through the API.
GET http://{{host}}/auditlog/widget/seed-long
HTTP 200
[Asserts]
jsonpath "$[?(@.version==150)].payload.name" == "v150"

# Nothing left to thin: a second run deletes nothing.
POST http://{{host}}/auditlog/compact
HTTP 200
[Asserts]
jsonpath "$.models" == 0
jsonpath "$.deleted" == 0
