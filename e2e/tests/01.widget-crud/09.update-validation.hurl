# =============================================================================
# widgets · an update with invalid values is refused and changes nothing
#
# docs/swagger.yaml, PUT /widgets/{id}: 400 "invalid argument";
# UpdateWidgetReq.name maxLength 100, description maxLength 500.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "stable", "description": "stays the same"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# 101 characters in the name (Cyrillic: the limit counts characters).
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "яяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяя"}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "name"

# 501 characters in the description.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"description": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "description"

# A name of the wrong type.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": 5}
HTTP 400

# Not JSON.
PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
`not json`
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# The widget is as it was.
QUERY http://{{stend_host}}/api/querier
```
SELECT name, description FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].name" == "stable"
jsonpath "$[0].description" == "stays the same"
