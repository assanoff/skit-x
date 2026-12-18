# =============================================================================
# widgets · a widget that does not exist, an id that is not an id
#
# docs/swagger.yaml: GET, PUT and DELETE of /widgets/{id} answer 404 "not found";
# a malformed id is "invalid argument" (400).
# =============================================================================

# A well-formed id nobody owns: 404 for all three operations.
GET http://{{host}}/widgets/00000000-0000-4000-8000-000000000404
HTTP 404
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == "not_found"

PUT http://{{host}}/widgets/00000000-0000-4000-8000-000000000404
Content-Type: application/json
{"name": "ghost"}
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

DELETE http://{{host}}/widgets/00000000-0000-4000-8000-000000000404
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

# An id that is not a UUID: 400 for all three operations.
GET http://{{host}}/widgets/not-a-uuid
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

PUT http://{{host}}/widgets/not-a-uuid
Content-Type: application/json
{"name": "ghost"}
HTTP 400

DELETE http://{{host}}/widgets/not-a-uuid
HTTP 400

# Deleting twice: the second time the widget is gone.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "delete-me"}
HTTP 201
[Captures]
id: jsonpath "$.id"

DELETE http://{{host}}/widgets/{{id}}
HTTP 204

DELETE http://{{host}}/widgets/{{id}}
HTTP 404

# A request to update a deleted widget does not bring it back.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "delete-me-2"}
HTTP 404

GET http://{{host}}/widgets/{{id}}
HTTP 404
