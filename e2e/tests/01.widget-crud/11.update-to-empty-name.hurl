# =============================================================================
# widgets · an update cannot leave a widget without a name
#
# QA practice, a question to the spec: POST /widgets requires a non-empty name
# (docs/swagger.yaml, CreateWidgetReq.required). A widget with an empty name
# must not be reachable through PUT either, or the rule of the create request is
# a rule of the entrance only. The spec does not say; the test expects the same
# 400 as for create.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "has-a-name"}
HTTP 201
[Captures]
id: jsonpath "$.id"

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": ""}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "name"

GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "has-a-name"
