# Widget CRUD against the running service. Drives the REST surface end-to-end so
# the coverage-instrumented binary records the bootstrap, routing and handler
# paths a real process exercises (see `make cover`).

# Create
POST http://{{host}}/widgets
Content-Type: application/json
{
  "name": "alpha",
  "description": "first widget"
}
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
jsonpath "$.id" exists
jsonpath "$.name" == "alpha"
jsonpath "$.description" == "first widget"

# Get it back
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"
jsonpath "$.name" == "alpha"

# The list contains the created widget.
#
# The endpoint does not return a bare array but the SDK pagination envelope
# {error_code, data:{items, pagination}}, so the items are data.items, not the
# root of the answer.
#
# The check is not "the list is not empty" but "THIS widget is in the list":
# a filter by id gives exactly one node (ids are unique) and hurl collapses a
# one-element set into a scalar - hence ==, not count/contains. Paging does not
# get in the way: the default order is newest first (created_at DESC), so the
# widget just created is always on the first page.
GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.items[?(@.id == '{{id}}')].name" == "alpha"
jsonpath "$.data.items[?(@.id == '{{id}}')].description" == "first widget"

# Partial update
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{
  "name": "alpha-2"
}
HTTP 200
[Asserts]
jsonpath "$.name" == "alpha-2"
jsonpath "$.description" == "first widget"

# Delete
DELETE http://{{host}}/widgets/{{id}}
HTTP 204

# Gone
GET http://{{host}}/widgets/{{id}}
HTTP 404

# Bad id is a 400
GET http://{{host}}/widgets/not-a-uuid
HTTP 400
