# =============================================================================
# import · an accepted import ends with the widgets in the table
#
# docs/swagger.yaml, POST /widgets/import "Bulk-import widgets (async)": 202
# {scheduled, count} at once; the widgets arrive later, through a queue drained
# by an in-process worker (WORKER_INTERVAL=200ms in this stand). The test
# waits for the table with `retry` on the querier, never with a sleep.
# =============================================================================

POST http://{{host}}/widgets/import
Content-Type: application/json
{
  "widgets": [
    {"name": "bulk-1", "description": "first of the batch"},
    {"name": "bulk-2"},
    {"name": "Пакет-3 😀", "description": "non-Latin"}
  ]
}
HTTP 202
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.scheduled" == true
jsonpath "$.count" == 3

# Wait until the queue has put all three into the table.
QUERY http://{{stend_host}}/api/querier
[Options]
retry: 30
retry-interval: 200ms
```
SELECT name, description FROM widgets ORDER BY name COLLATE "C"
```
HTTP 200
[Asserts]
jsonpath "$" count == 3

# What arrived: every name and description, with ids and times set by the service.
QUERY http://{{stend_host}}/api/querier
```
SELECT name, description,
       id IS NOT NULL AS has_id,
       abs(extract(epoch FROM now() - created_at)) < 60 AS created_just_now
FROM widgets ORDER BY name COLLATE "C"
```
HTTP 200
[Asserts]
jsonpath "$[0].name" == "bulk-1"
jsonpath "$[0].description" == "first of the batch"
jsonpath "$[1].name" == "bulk-2"
jsonpath "$[1].description" == ""
jsonpath "$[2].name" == "Пакет-3 😀"
jsonpath "$[2].description" == "non-Latin"
jsonpath "$[0].has_id" == true
jsonpath "$[2].created_just_now" == true

# Served by the API like any other widget.
GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.pagination.total_items" == 3
jsonpath "$.data.items[?(@.name == 'bulk-1')].description" == "first of the batch"

# An import is not done twice: a few worker rounds later there are still three.
GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 3
