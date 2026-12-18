# =============================================================================
# list · an invalid page number is refused
#
# proto/widget/v1/widget.proto: "1-based page number". Page 0, a negative page,
# a word and a fraction are not pages: 400 "invalid argument". The OpenAPI
# document does not describe the parameter (a question to the spec).
# =============================================================================

GET http://{{host}}/widgets
[QueryStringParams]
page: 0
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

GET http://{{host}}/widgets
[QueryStringParams]
page: -1
HTTP 400

GET http://{{host}}/widgets
[QueryStringParams]
page: abc
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

GET http://{{host}}/widgets
[QueryStringParams]
page: 1.5
HTTP 400

# The next valid request is not affected.
GET http://{{host}}/widgets
[QueryStringParams]
page: 1
HTTP 200
