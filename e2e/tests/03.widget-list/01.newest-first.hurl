# =============================================================================
# list · widgets come newest first
#
# migration 0010_widgets_keyset_index.sql: the list is ordered by
# created_at DESC, id DESC - the newest widget first, and among widgets of the
# same moment the larger id first, so the order is the same on every request.
# The rows are seeded with the querier, so their creation times are exact.
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {
      "id": "5eed0000-0000-4000-8000-000000000001",
      "name": "oldest",
      "created_at": "2026-01-01T10:00:00Z",
      "updated_at": "2026-01-01T10:00:00Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000002",
      "name": "middle",
      "created_at": "2026-01-02T10:00:00Z",
      "updated_at": "2026-01-02T10:00:00Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000003",
      "name": "tie-low-id",
      "created_at": "2026-01-03T10:00:00Z",
      "updated_at": "2026-01-03T10:00:00Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000004",
      "name": "tie-high-id",
      "created_at": "2026-01-03T10:00:00Z",
      "updated_at": "2026-01-03T10:00:00Z"
    }
  ]
}
HTTP 200

GET http://{{host}}/widgets
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.data.items" count == 4
jsonpath "$.data.items[0].name" == "tie-high-id"
jsonpath "$.data.items[1].name" == "tie-low-id"
jsonpath "$.data.items[2].name" == "middle"
jsonpath "$.data.items[3].name" == "oldest"

# A widget created now is newer than all of them: first.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "just-created"}
HTTP 201

GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 5
jsonpath "$.data.items[0].name" == "just-created"
jsonpath "$.data.items[1].name" == "tie-high-id"
