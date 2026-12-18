# =============================================================================
# translations · when no translation applies, the answer is the usual one
#
# Source: config help of skit-x: responses are translated "when a translation
# exists"; otherwise nothing changes. QA practice: a language the service does
# not support is not an error and breaks nothing, and an error answer stays an
# error answer (the same status and machine-readable code) whatever the request
# language. Whether the text of an error is translated is not specified.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "Plain", "description": "No translation saved"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# Supported language, but this widget has no translation into it.
GET http://{{host}}/widgets/{{id}}
X-Language: kk
HTTP 200
[Asserts]
jsonpath "$.name" == "Plain"
jsonpath "$.description" == "No translation saved"

# Languages the service does not support (a real one, an invented one, noise).
GET http://{{host}}/widgets/{{id}}
X-Language: en
HTTP 200
[Asserts]
jsonpath "$.name" == "Plain"

GET http://{{host}}/widgets/{{id}}
Accept-Language: xx
HTTP 200
[Asserts]
jsonpath "$.name" == "Plain"

GET http://{{host}}/widgets/{{id}}
X-Language: !!!
HTTP 200
[Asserts]
jsonpath "$.name" == "Plain"

# Errors asked for in Kazakh: the same status and the same codes as without it.
GET http://{{host}}/widgets/00000000-0000-4000-8000-000000000000
X-Language: kk
HTTP 404
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == "not_found"
jsonpath "$.detail" isString
jsonpath "$.detail" != ""

GET http://{{host}}/widgets/not-an-id
X-Language: kk
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

POST http://{{host}}/widgets
Content-Type: application/json
Accept-Language: kk
{"name": ""}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "name"
