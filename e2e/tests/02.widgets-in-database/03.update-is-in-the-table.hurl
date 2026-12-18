# =============================================================================
# database · an update through the API is in the table
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [{
    "id": "5eed0000-0000-4000-8000-000000000003",
    "name": "before-update",
    "description": "kept by a partial update",
    "created_at": "2026-01-01T10:00:00Z",
    "updated_at": "2026-01-01T10:00:00Z"
  }]
}
HTTP 200

PUT http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000003
Content-Type: application/json
{"name": "after-update"}
HTTP 200

# The new name, the old description, the creation time untouched, and the
# update time moved from the seeded value to now.
QUERY http://{{stend_host}}/api/querier
```
SELECT name, description,
       created_at = '2026-01-01T10:00:00Z' AS created_untouched,
       updated_at > created_at AS updated_moved,
       abs(extract(epoch FROM now() - updated_at)) < 60 AS updated_just_now
FROM widgets WHERE id = '5eed0000-0000-4000-8000-000000000003'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "after-update"
jsonpath "$[0].description" == "kept by a partial update"
jsonpath "$[0].created_untouched" == true
jsonpath "$[0].updated_moved" == true
jsonpath "$[0].updated_just_now" == true

# The structured update of the querier goes the other way: what it writes, the
# API reads.
POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "update",
  "table": "widgets",
  "set": {"description": "changed in the table"},
  "where": [{"column": "id", "op": "eq", "value": "5eed0000-0000-4000-8000-000000000003"}]
}
HTTP 200
[Asserts]
jsonpath "$.rows_affected" == 1

GET http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000003
HTTP 200
[Asserts]
jsonpath "$.name" == "after-update"
jsonpath "$.description" == "changed in the table"
