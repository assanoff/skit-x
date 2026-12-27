# =============================================================================
# gRPC · a widget is created, read, listed, renamed and deleted
#
# Source: proto/widget/v1/widget.proto; the REST twin is 01.widget-crud/01. The
# gRPC bridge of stend makes the calls: POST /api/grpc/<service>/<method> with
# the request message as JSON. HTTP 200 says that the call was made; code says
# how it ended, and body is the answer message.
# =============================================================================

POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/CreateWidget
{"name": "grpc-alpha", "description": "via grpc"}
HTTP 200
[Captures]
id: jsonpath "$.body.widget.id"
[Asserts]
jsonpath "$.code" == "OK"
jsonpath "$.body.widget.id" isUuid
jsonpath "$.body.widget.name" == "grpc-alpha"
jsonpath "$.body.widget.description" == "via grpc"
jsonpath "$.body.widget.createdAt" isIsoDate

POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/GetWidget
{"id": "{{id}}"}
HTTP 200
[Asserts]
jsonpath "$.code" == "OK"
jsonpath "$.body.widget.id" == "{{id}}"
jsonpath "$.body.widget.name" == "grpc-alpha"

# No body is the empty message: the page and its size default in the service.
POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/ListWidgets
HTTP 200
[Asserts]
jsonpath "$.code" == "OK"
jsonpath "$.body.widgets" count == 1
jsonpath "$.body.widgets[0].id" == "{{id}}"

# Only the name is sent: the description stays.
POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/UpdateWidget
{"id": "{{id}}", "name": "grpc-beta"}
HTTP 200
[Asserts]
jsonpath "$.code" == "OK"
jsonpath "$.body.widget.name" == "grpc-beta"
jsonpath "$.body.widget.description" == "via grpc"

# The REST API serves the same widget.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "grpc-beta"

POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/DeleteWidget
{"id": "{{id}}"}
HTTP 200
[Asserts]
jsonpath "$.code" == "OK"

# It is gone, and the list is empty: [], not a missing field.
POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/GetWidget
{"id": "{{id}}"}
HTTP 200
[Asserts]
jsonpath "$.code" == "NOT_FOUND"
jsonpath "$.body" == null

POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/ListWidgets
HTTP 200
[Asserts]
jsonpath "$.code" == "OK"
jsonpath "$.body.widgets" count == 0
