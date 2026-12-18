# =============================================================================
# widgets · renaming a widget to a name another widget owns is a conflict
#
# migration 0001_init.sql: UNIQUE INDEX widgets_name_key. Creating a widget with
# a taken name is answered 409 "already_exists"; renaming one to a taken name is
# the same conflict and has the same answer - a clash of names is the client's
# doing, never a 500 (docs/swagger.yaml lists no 5xx).
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "owner", "description": "owns the name"}
HTTP 201

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "other", "description": "wants the name"}
HTTP 201
[Captures]
id: jsonpath "$.id"

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "owner"}
HTTP 409
[Asserts]
jsonpath "$.code" == "already_exists"

# Nothing changed: the second widget kept its name.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "other"
jsonpath "$.description" == "wants the name"

# Renaming a widget to its own name is not a conflict.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "other"}
HTTP 200
