# =============================================================================
# users · refused requests: taken email, invalid input, unknown id
#
# Source: migration 0006_users.sql (users_email_key, a unique index on the
# email: "already exists" is a 409, as for a taken widget name); QA practice
# for the rest (invalid input is a 400 naming the field, an id nobody has is a
# 404, an id that is not an id is a 400). The routes are not in docs/swagger.yaml
# (a question to the spec). Refused requests write nothing.
# =============================================================================

POST http://{{host}}/users
Content-Type: application/json
{"email": "carol@example.com", "name": "Carol"}
HTTP 201
[Captures]
id_c: jsonpath "$.id"

POST http://{{host}}/users
Content-Type: application/json
{"email": "dave@example.com", "name": "Dave"}
HTTP 201
[Captures]
id_d: jsonpath "$.id"

# A taken email: on create and on update.
POST http://{{host}}/users
Content-Type: application/json
{"email": "carol@example.com", "name": "Another Carol"}
HTTP 409
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.code" == "already_exists"

PUT http://{{host}}/users/{{id_d}}
Content-Type: application/json
{"email": "carol@example.com"}
HTTP 409
[Asserts]
jsonpath "$.code" == "already_exists"

# Invalid input names the field.
POST http://{{host}}/users
Content-Type: application/json
{"email": "", "name": "No Email"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "email"

POST http://{{host}}/users
Content-Type: application/json
{"email": "not-an-email", "name": "Bad Email"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "email"

POST http://{{host}}/users
Content-Type: application/json
{"email": "erin@example.com", "name": ""}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "name"

PUT http://{{host}}/users/{{id_d}}
Content-Type: application/json
{"email": "not-an-email"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "email"

POST http://{{host}}/users
Content-Type: application/json
`{this is not json`
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# An id nobody has, and an id that is not an id.
GET http://{{host}}/users/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

PUT http://{{host}}/users/00000000-0000-4000-8000-000000000000
Content-Type: application/json
{"name": "Nobody"}
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

DELETE http://{{host}}/users/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

GET http://{{host}}/users/not-an-id
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# A page number below the first.
GET http://{{host}}/users
[QueryStringParams]
page: 0
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# Nothing changed: Carol and Dave, as created.
QUERY http://{{stend_host}}/api/querier
```
SELECT email, name FROM users ORDER BY email
```
HTTP 200
[Asserts]
jsonpath "$" count == 2
jsonpath "$[0].email" == "carol@example.com"
jsonpath "$[0].name" == "Carol"
jsonpath "$[1].email" == "dave@example.com"
jsonpath "$[1].name" == "Dave"
