# =============================================================================
# list · an invalid cursor is a client error
#
# Source: QA practice (a value taken from the client that cannot be understood
# is a 400 with the code invalid_argument, as the other bad inputs of this
# service; docs/swagger.yaml lists no 5xx for the widget routes). The route is
# not in docs/swagger.yaml (a question). The cursor is opaque to the client.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "cursor-seed"}
HTTP 201

# Not even encoded text.
GET http://{{host}}/widgets/cursor
[QueryStringParams]
cursor: !!!not-a-cursor!!!
HTTP 400
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == "invalid_argument"

# Well-formed text ("garbage" in base64) that this service never issued.
GET http://{{host}}/widgets/cursor
[QueryStringParams]
cursor: Z2FyYmFnZQ
HTTP 400
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == "invalid_argument"
