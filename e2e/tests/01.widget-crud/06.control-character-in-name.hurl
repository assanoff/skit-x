# =============================================================================
# widgets · a control character in the name is a client error
#
# QA practice (control characters): the NUL character cannot be stored in a
# PostgreSQL text column. A bad value from the client is a 400 "invalid
# argument", not a 500, and nothing is stored. The spec is silent on which
# characters a name may hold: a question.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "bad\u0000name"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# The same in the description.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "fine-name", "description": "bad\u0000description"}
HTTP 400

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 0
