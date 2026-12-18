# =============================================================================
# list · the widget count follows the table
#
# docs/swagger.yaml, GET /widgets/count: "Cached widget count". A background
# poller refreshes the cache (WORKER_COUNT_INTERVAL=1s in this stand), so right
# after a change the number may be old: the test waits for the new one with
# retry, and never with a fixed sleep.
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {"id": "5eed0000-0000-4000-8000-000000000001", "name": "c-1",
     "created_at": "2026-01-01T10:00:00Z", "updated_at": "2026-01-01T10:00:00Z"},
    {"id": "5eed0000-0000-4000-8000-000000000002", "name": "c-2",
     "created_at": "2026-01-01T10:00:00Z", "updated_at": "2026-01-01T10:00:00Z"},
    {"id": "5eed0000-0000-4000-8000-000000000003", "name": "c-3",
     "created_at": "2026-01-01T10:00:00Z", "updated_at": "2026-01-01T10:00:00Z"}
  ]
}
HTTP 200

# Seeded: three.
GET http://{{host}}/widgets/count
[Options]
retry: 20
retry-interval: 200ms
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.count" == 3

# Created through the API: four.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "c-4"}
HTTP 201
[Captures]
id: jsonpath "$.id"

GET http://{{host}}/widgets/count
[Options]
retry: 20
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$.count" == 4

# Deleted through the API: three again.
DELETE http://{{host}}/widgets/{{id}}
HTTP 204

GET http://{{host}}/widgets/count
[Options]
retry: 20
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$.count" == 3
