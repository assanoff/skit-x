# =============================================================================
# gateway · get, update and delete a widget over the gRPC HTTP gateway
#
# Source: proto/widget/v1/widget.proto: GET /v1/widgets/{id}, PATCH
# /v1/widgets/{id} (body "*"), DELETE /v1/widgets/{id}. UpdateWidgetRequest
# gives name and description "explicit presence so the server can distinguish
# unset from empty (partial update)". The gateway answers with the proto's field
# names in camelCase (createdAt). The gateway and the REST API share the data.
# =============================================================================

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "gw-widget", "description": "made on the gateway"}
HTTP 200
[Captures]
id: jsonpath "$.widget.id"
[Asserts]
jsonpath "$.widget.name" == "gw-widget"

GET http://{{gateway_host}}/v1/widgets/{{id}}
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.widget.id" == "{{id}}"
jsonpath "$.widget.name" == "gw-widget"
jsonpath "$.widget.description" == "made on the gateway"
jsonpath "$.widget.createdAt" isString
jsonpath "$.widget.updatedAt" isString

# Update only the name: the description stays.
PATCH http://{{gateway_host}}/v1/widgets/{{id}}
Content-Type: application/json
{"name": "gw-renamed"}
HTTP 200
[Asserts]
jsonpath "$.widget.id" == "{{id}}"
jsonpath "$.widget.name" == "gw-renamed"
jsonpath "$.widget.description" == "made on the gateway"

# An explicit empty description is a value: it clears the description.
PATCH http://{{gateway_host}}/v1/widgets/{{id}}
Content-Type: application/json
{"description": ""}
HTTP 200
[Asserts]
jsonpath "$.widget.name" == "gw-renamed"
jsonpath "$.widget.description" == ""

# The REST API and the table see what the gateway wrote.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "gw-renamed"
jsonpath "$.description" == ""

QUERY http://{{stend_host}}/api/querier
```
SELECT name, description FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "gw-renamed"
jsonpath "$[0].description" == ""

# Delete: an empty answer, then the widget is gone everywhere.
DELETE http://{{gateway_host}}/v1/widgets/{{id}}
HTTP 200

GET http://{{gateway_host}}/v1/widgets/{{id}}
HTTP 404

GET http://{{host}}/widgets/{{id}}
HTTP 404

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 0
