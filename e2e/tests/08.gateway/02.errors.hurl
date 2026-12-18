# =============================================================================
# gateway · the errors of the gateway are the gRPC codes over HTTP
#
# Source: proto/widget/v1/widget.proto (the gateway is the HTTP face of the gRPC
# service; grpc-gateway maps the status codes: NOT_FOUND (5) is 404,
# INVALID_ARGUMENT (3) is 400, ALREADY_EXISTS (6) is 409) | docs/swagger.yaml
# (400 invalid argument, 404 not found on the REST twin). The body is
# {code, message, details}. A refused request changes nothing.
# =============================================================================

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "gw-existing"}
HTTP 200
[Captures]
id: jsonpath "$.widget.id"

# An id nobody has: 404 for get, update and delete.
GET http://{{gateway_host}}/v1/widgets/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == 5

PATCH http://{{gateway_host}}/v1/widgets/00000000-0000-4000-8000-000000000000
Content-Type: application/json
{"name": "nobody"}
HTTP 404
[Asserts]
jsonpath "$.code" == 5

DELETE http://{{gateway_host}}/v1/widgets/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
jsonpath "$.code" == 5

# An id that is not an id: 400.
GET http://{{gateway_host}}/v1/widgets/not-an-id
HTTP 400
[Asserts]
jsonpath "$.code" == 3

DELETE http://{{gateway_host}}/v1/widgets/not-an-id
HTTP 400
[Asserts]
jsonpath "$.code" == 3

# Create: a missing name names the field; a name of 101 characters is too long;
# a body that is not JSON; a name that is taken.
POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": ""}
HTTP 400
[Asserts]
jsonpath "$.code" == 3
jsonpath "$.details[0].fieldViolations[0].field" == "name"

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa"}
HTTP 400
[Asserts]
jsonpath "$.code" == 3
jsonpath "$.details[0].fieldViolations[0].field" == "name"

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
`{this is not json`
HTTP 400
[Asserts]
jsonpath "$.code" == 3

POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "gw-existing"}
HTTP 409
[Asserts]
jsonpath "$.code" == 6

# None of it changed anything: the one widget, as created.
QUERY http://{{stend_host}}/api/querier
```
SELECT id, name FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].id" == "{{id}}"
jsonpath "$[0].name" == "gw-existing"
