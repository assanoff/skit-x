# =============================================================================
# widgets · a malformed or incomplete create request is refused
#
# docs/swagger.yaml, POST /widgets: 400 "invalid argument"; CreateWidgetReq
# requires name. Whatever is wrong, the answer is 400 and no widget is stored.
# =============================================================================

# The name is missing.
POST http://{{host}}/widgets
Content-Type: application/json
{"description": "no name"}
HTTP 400
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "name"

# The name is empty.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": ""}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "name"

# The name is null.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": null}
HTTP 400

# The name is a number, not a string.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": 5}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# The body is not JSON.
POST http://{{host}}/widgets
Content-Type: application/json
`this is not json`
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# The body is empty.
POST http://{{host}}/widgets
Content-Type: application/json
HTTP 400

# Nothing was stored by any of the refused requests.
QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 0
