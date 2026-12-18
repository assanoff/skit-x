# =============================================================================
# gateway · an update is validated like a create
#
# Source: docs/swagger.yaml UpdateWidgetReq (name maxLength 100, description
# maxLength 500, the same limits as create) and the unique index of
# 0001_init.sql (a taken name is "already exists", as on create) | QA practice
# (an update must not accept what a create refuses: a widget with an empty name
# or a name of 101 characters). The REST twin has the same defects (see
# 01.widget-crud/10 and 11); the gateway is checked here by itself.
# =============================================================================

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "gw-keeper", "description": "stays"}
HTTP 200
[Captures]
id: jsonpath "$.widget.id"

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "gw-other"}
HTTP 200

# A name of 101 characters: refused, the widget is as it was.
PATCH http://{{gateway_host}}/v1/widgets/{{id}}
Content-Type: application/json
{"name": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}
HTTP 400
[Asserts]
jsonpath "$.code" == 3
jsonpath "$.details[0].fieldViolations[0].field" == "name"

# An empty name: refused.
PATCH http://{{gateway_host}}/v1/widgets/{{id}}
Content-Type: application/json
{"name": ""}
HTTP 400
[Asserts]
jsonpath "$.code" == 3

# A name another widget owns: already exists.
PATCH http://{{gateway_host}}/v1/widgets/{{id}}
Content-Type: application/json
{"name": "gw-other"}
HTTP 409
[Asserts]
jsonpath "$.code" == 6

QUERY http://{{stend_host}}/api/querier
```
SELECT name, description FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].name" == "gw-keeper"
jsonpath "$[0].description" == "stays"
