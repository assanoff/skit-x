# =============================================================================
# audit trail · every change of a widget is a numbered version
#
# Source: the config help of skit-x (the audit log keeps the history of a model
# by versions, "thinned" by compaction) | QA practice. The routes
# /auditlog/widget/{id} (the versions), .../diff?current=&target= (text of the
# difference between two versions) and .../changes are not in docs/swagger.yaml
# (a question to the spec). The table audit_log is the SDK's (found with the
# querier: model_type, model_id, version, payload JSON, created_at).
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "audit-one", "description": "first text"}
HTTP 201
[Captures]
id: jsonpath "$.id"

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "audit-two"}
HTTP 200

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"description": "second text"}
HTTP 200

# Three versions, oldest first, each with the widget as it was then.
GET http://{{host}}/auditlog/widget/{{id}}
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$" count == 3
jsonpath "$[0].version" == 1
jsonpath "$[1].version" == 2
jsonpath "$[2].version" == 3
jsonpath "$[0].model_type" == "widget"
jsonpath "$[0].model_id" == "{{id}}"
jsonpath "$[0].payload.name" == "audit-one"
jsonpath "$[0].payload.description" == "first text"
jsonpath "$[1].payload.name" == "audit-two"
jsonpath "$[1].payload.description" == "first text"
jsonpath "$[2].payload.name" == "audit-two"
jsonpath "$[2].payload.description" == "second text"

# The same three rows are in the table; reading the history adds nothing.
QUERY http://{{stend_host}}/api/querier
```
SELECT version FROM audit_log WHERE model_type = 'widget' AND model_id = '{{id}}' ORDER BY version
```
HTTP 200
[Asserts]
jsonpath "$" count == 3
jsonpath "$[0].version" == 1
jsonpath "$[2].version" == 3

# The difference of version 2 against version 1: both names appear, in text.
GET http://{{host}}/auditlog/widget/{{id}}/diff
[QueryStringParams]
current: 2
target: 1
HTTP 200
[Asserts]
jsonpath "$.model_type" == "widget"
jsonpath "$.model_id" == "{{id}}"
jsonpath "$.diff" contains "audit-one"
jsonpath "$.diff" contains "audit-two"

# A version against itself: no difference.
GET http://{{host}}/auditlog/widget/{{id}}/diff
[QueryStringParams]
current: 3
target: 3
HTTP 200
[Asserts]
jsonpath "$.diff" == ""

# A version that does not exist is not found; the parameters are required.
GET http://{{host}}/auditlog/widget/{{id}}/diff
[QueryStringParams]
current: 3
target: 9
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

GET http://{{host}}/auditlog/widget/{{id}}/diff
[QueryStringParams]
current: 3
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

GET http://{{host}}/auditlog/widget/{{id}}/diff
[QueryStringParams]
current: three
target: 1
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
