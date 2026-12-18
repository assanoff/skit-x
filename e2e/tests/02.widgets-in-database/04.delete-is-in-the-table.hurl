# =============================================================================
# database · a delete through the API removes the row, and only that row
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {"id": "5eed0000-0000-4000-8000-000000000004", "name": "to-delete",
     "created_at": "2026-01-01T10:00:00Z", "updated_at": "2026-01-01T10:00:00Z"},
    {"id": "5eed0000-0000-4000-8000-000000000005", "name": "to-keep",
     "created_at": "2026-01-01T10:00:00Z", "updated_at": "2026-01-01T10:00:00Z"}
  ]
}
HTTP 200

DELETE http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000004
HTTP 204

# Gone from the table, the neighbour stays.
QUERY http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "select",
  "table": "widgets",
  "columns": ["id", "name"],
  "order_by": [{"column": "name"}]
}
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].id" == "5eed0000-0000-4000-8000-000000000005"
jsonpath "$[0].name" == "to-keep"

# And the name of the deleted widget is free again.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "to-delete"}
HTTP 201
