# =============================================================================
# widgets · an update changes only the fields that are sent
#
# docs/swagger.yaml, PUT /widgets/{id}: UpdateWidgetReq has no required field
# ("fields to update"); the proto calls it a partial update. The id and the
# creation time never change.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "before", "description": "keep me"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# The creation time as the widget keeps it (the create answer may carry a finer
# fraction of a second than the database stores).
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Captures]
created_at: jsonpath "$.created_at"

# Only the description: the name stays.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"description": "changed"}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"
jsonpath "$.name" == "before"
jsonpath "$.description" == "changed"
jsonpath "$.created_at" == "{{created_at}}"

# Only the name: the description stays.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "after"}
HTTP 200
[Asserts]
jsonpath "$.name" == "after"
jsonpath "$.description" == "changed"

# An empty description is a value, not "absent": it clears the description.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"description": ""}
HTTP 200
[Asserts]
jsonpath "$.name" == "after"
jsonpath "$.description" == ""

# Nothing to change: the widget stays as it is.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{}
HTTP 200
[Asserts]
jsonpath "$.name" == "after"
jsonpath "$.description" == ""

# What the update answered is what the widget is.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "after"
jsonpath "$.description" == ""
jsonpath "$.created_at" == "{{created_at}}"
