# =============================================================================
# users · create, read, update, list, page by cursor, delete
#
# Source: migration 0006_users.sql (users: id, email, name, created_at,
# updated_at; a unique index on the email). The routes /users and /users/cursor
# are not in docs/swagger.yaml (a question to the spec); the shapes are those of
# the widget routes: the list is {data: {items, pagination}}, the cursor list is
# {data: {items, next}}, the newest first. What the API wrote is checked in the
# table with the querier.
# =============================================================================

POST http://{{host}}/users
Content-Type: application/json
{"email": "alice@example.com", "name": "Alice"}
HTTP 201
[Captures]
id_a: jsonpath "$.id"
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.id" isString
jsonpath "$.email" == "alice@example.com"
jsonpath "$.name" == "Alice"

POST http://{{host}}/users
Content-Type: application/json
{"email": "bob@example.com", "name": "Bob"}
HTTP 201
[Captures]
id_b: jsonpath "$.id"

# The row is what the API said.
QUERY http://{{stend_host}}/api/querier
```
SELECT email, name FROM users WHERE id = '{{id_a}}'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].email" == "alice@example.com"
jsonpath "$[0].name" == "Alice"

GET http://{{host}}/users/{{id_a}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id_a}}"
jsonpath "$.email" == "alice@example.com"
jsonpath "$.name" == "Alice"

# The list: both, the newest first, with the totals.
GET http://{{host}}/users
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 2
jsonpath "$.data.items[0].id" == "{{id_b}}"
jsonpath "$.data.items[1].id" == "{{id_a}}"
jsonpath "$.data.pagination.total_items" == 2
jsonpath "$.data.pagination.current_page" == 1

# The cursor list, one by one: Bob with a cursor, then Alice and the end.
GET http://{{host}}/users/cursor
[QueryStringParams]
limit: 1
HTTP 200
[Captures]
cursor: jsonpath "$.data.next"
[Asserts]
jsonpath "$.data.items" count == 1
jsonpath "$.data.items[0].id" == "{{id_b}}"
jsonpath "$.data.next" isString

GET http://{{host}}/users/cursor
[QueryStringParams]
limit: 1
cursor: {{cursor}}
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 1
jsonpath "$.data.items[0].id" == "{{id_a}}"
jsonpath "$.data.next" not exists

# Update the name only: the email stays. Then the email only: the name stays.
PUT http://{{host}}/users/{{id_a}}
Content-Type: application/json
{"name": "Alice Smith"}
HTTP 200
[Asserts]
jsonpath "$.name" == "Alice Smith"
jsonpath "$.email" == "alice@example.com"

PUT http://{{host}}/users/{{id_a}}
Content-Type: application/json
{"email": "alice.smith@example.com"}
HTTP 200
[Asserts]
jsonpath "$.name" == "Alice Smith"
jsonpath "$.email" == "alice.smith@example.com"

QUERY http://{{stend_host}}/api/querier
```
SELECT email, name, updated_at > created_at AS touched FROM users WHERE id = '{{id_a}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].email" == "alice.smith@example.com"
jsonpath "$[0].name" == "Alice Smith"
jsonpath "$[0].touched" == true

# Delete: no content, then gone from the API and from the table; Bob stays.
DELETE http://{{host}}/users/{{id_a}}
HTTP 204

GET http://{{host}}/users/{{id_a}}
HTTP 404

QUERY http://{{stend_host}}/api/querier
```
SELECT id FROM users
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].id" == "{{id_b}}"
