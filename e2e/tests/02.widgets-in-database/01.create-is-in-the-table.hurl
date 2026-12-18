# =============================================================================
# database · what the API creates is in the table
#
# stend's querier reads PostgreSQL directly, so the test sees what the service
# really stored, not only what it says. Schema: migration 0001_init.sql
# (widgets: id, name, description, created_at, updated_at).
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "stored-widget", "description": "stored with the querier"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# The structured form of the querier: table, columns, where. One row, with the
# values the API answered.
QUERY http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "select",
  "table": "widgets",
  "columns": ["id", "name", "description"],
  "where": [{"column": "name", "op": "eq", "value": "stored-widget"}]
}
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].id" == "{{id}}"
jsonpath "$[0].name" == "stored-widget"
jsonpath "$[0].description" == "stored with the querier"

# The raw form: the timestamps are set by the service, close to "now", and an
# update has not happened yet.
QUERY http://{{stend_host}}/api/querier
```
SELECT abs(extract(epoch FROM now() - created_at)) < 60 AS created_just_now,
       updated_at >= created_at AS updated_not_before_created
FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].created_just_now" == true
jsonpath "$[0].updated_not_before_created" == true

# Without a description the row has the default, an empty string.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "no-description-widget"}
HTTP 201
[Captures]
id2: jsonpath "$.id"

QUERY http://{{stend_host}}/api/querier
```
SELECT description FROM widgets WHERE id = '{{id2}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].description" == ""

# Two widgets, two rows.
QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 2
