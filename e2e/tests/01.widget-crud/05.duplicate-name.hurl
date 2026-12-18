# =============================================================================
# widgets · a name is unique
#
# migration 0001_init.sql: UNIQUE INDEX widgets_name_key ON widgets (name). The
# service answers a clash with 409 and code "already_exists" (docs/swagger.yaml
# lists no 409 for POST /widgets: a question to the spec). A row put into the
# table with the querier counts as much as a widget created through the API.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "unique-name", "description": "the first one"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# The same name again, with another description: refused.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "unique-name", "description": "the second one"}
HTTP 409
[Asserts]
jsonpath "$.code" == "already_exists"

# The first widget is untouched.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.description" == "the first one"

# A name that is taken by a row seeded with the querier is taken for the API too.
POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [{
    "id": "5eed0000-0000-4000-8000-000000000001",
    "name": "seeded-name",
    "created_at": "2026-01-01T10:00:00Z",
    "updated_at": "2026-01-01T10:00:00Z"
  }]
}
HTTP 200

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "seeded-name"}
HTTP 409
[Asserts]
jsonpath "$.code" == "already_exists"

# Two rows in the table: the refused requests added nothing.
QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 2
