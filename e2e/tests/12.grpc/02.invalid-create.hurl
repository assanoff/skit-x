# =============================================================================
# gRPC · a widget without a name is refused, and the answer names the field
#
# Source: docs/swagger.yaml (name is required, as on the REST create); the errors
# of gRPC: INVALID_ARGUMENT with a google.rpc.BadRequest in the details.
# =============================================================================

POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/CreateWidget
{"name": "", "description": "no name"}
HTTP 200
[Asserts]
jsonpath "$.code" == "INVALID_ARGUMENT"
jsonpath "$.details" count == 1
jsonpath "$.details[0]['@type']" endsWith "/google.rpc.BadRequest"
jsonpath "$.details[0].fieldViolations[0].field" == "name"
jsonpath "$.body" == null

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 0
