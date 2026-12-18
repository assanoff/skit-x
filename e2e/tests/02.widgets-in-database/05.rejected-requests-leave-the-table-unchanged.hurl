# =============================================================================
# database · a refused request has no side effects
#
# docs/swagger.yaml: 400 on invalid input, 404 on an unknown id, and (migration
# 0001_init.sql, unique name) a conflict on a taken name. Whatever is refused
# leaves the table exactly as it was.
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [{
    "id": "5eed0000-0000-4000-8000-000000000006",
    "name": "the-only-widget",
    "description": "must stay as it is",
    "created_at": "2026-01-01T10:00:00Z",
    "updated_at": "2026-01-01T10:00:00Z"
  }]
}
HTTP 200

# Invalid create.
POST http://{{host}}/widgets
Content-Type: application/json
{"description": "no name"}
HTTP 400

# Create with the name of the existing widget.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "the-only-widget", "description": "an impostor"}
HTTP 409

# Update with a value that is too long.
PUT http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000006
Content-Type: application/json
{"name": "яяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяя"}
HTTP 400

# Update and delete of an id nobody owns.
PUT http://{{host}}/widgets/5eed0000-0000-4000-8000-0000000000ff
Content-Type: application/json
{"name": "ghost"}
HTTP 404

DELETE http://{{host}}/widgets/5eed0000-0000-4000-8000-0000000000ff
HTTP 404

# One row, byte for byte what was seeded.
QUERY http://{{stend_host}}/api/querier
```
SELECT id, name, description, created_at = '2026-01-01T10:00:00Z' AS created_same,
       updated_at = '2026-01-01T10:00:00Z' AS updated_same
FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].id" == "5eed0000-0000-4000-8000-000000000006"
jsonpath "$[0].name" == "the-only-widget"
jsonpath "$[0].description" == "must stay as it is"
jsonpath "$[0].created_same" == true
jsonpath "$[0].updated_same" == true
