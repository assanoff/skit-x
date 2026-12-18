# =============================================================================
# audit trail · the list of changes names only what changed
#
# Source: QA practice (an audit trail that reports a change that did not happen
# is wrong data). The route /auditlog/widget/{id}/changes lists, per version, the
# fields with their old and new values (not in docs/swagger.yaml: a question).
# Renaming a widget changes its name and its update time; the creation time is
# a fact of the past and is not touched.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "changes-one"}
HTTP 201
[Captures]
id: jsonpath "$.id"

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "changes-two"}
HTTP 200

GET http://{{host}}/auditlog/widget/{{id}}/changes
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$" count == 2
jsonpath "$[0].version" == 1
jsonpath "$[1].version" == 2
# Version 1 is the creation: the name appears with no old value.
jsonpath "$[0].changed_fields[?(@.key=='name')].new_value" == "changes-one"
# Version 2 renamed it: the name from one to two ...
jsonpath "$[1].changed_fields[?(@.key=='name')].old_value" == "changes-one"
jsonpath "$[1].changed_fields[?(@.key=='name')].new_value" == "changes-two"
# ... and the update time moved, but the creation time did not change.
jsonpath "$[1].changed_fields[?(@.key=='updated_at')].new_value" exists
jsonpath "$[1].changed_fields[?(@.key=='created_at')]" not exists
