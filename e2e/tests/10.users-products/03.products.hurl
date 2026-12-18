# =============================================================================
# products · create, read, update, list, page by cursor, delete, invalid input
#
# Source: migration 0007_products.sql (products: id, name, price BIGINT default
# 0, created_at, updated_at). The routes /products and /products/cursor are not
# in docs/swagger.yaml (a question to the spec); the shapes follow the widget
# routes. A price below zero is invalid (QA practice). What the API wrote is
# checked with the querier.
# =============================================================================

POST http://{{host}}/products
Content-Type: application/json
{"name": "Pen", "price": 150}
HTTP 201
[Captures]
id_pen: jsonpath "$.id"
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.name" == "Pen"
jsonpath "$.price" == 150

POST http://{{host}}/products
Content-Type: application/json
{"name": "Notebook", "price": 900}
HTTP 201
[Captures]
id_nb: jsonpath "$.id"

QUERY http://{{stend_host}}/api/querier
```
SELECT name, price FROM products WHERE id = '{{id_pen}}'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "Pen"
jsonpath "$[0].price" == 150

GET http://{{host}}/products/{{id_pen}}
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id_pen}}"
jsonpath "$.price" == 150

GET http://{{host}}/products
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 2
jsonpath "$.data.items[0].id" == "{{id_nb}}"
jsonpath "$.data.pagination.total_items" == 2

GET http://{{host}}/products/cursor
[QueryStringParams]
limit: 1
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 1
jsonpath "$.data.items[0].id" == "{{id_nb}}"
jsonpath "$.data.next" isString

# Update the price only: the name stays.
PUT http://{{host}}/products/{{id_pen}}
Content-Type: application/json
{"price": 200}
HTTP 200
[Asserts]
jsonpath "$.name" == "Pen"
jsonpath "$.price" == 200

QUERY http://{{stend_host}}/api/querier
```
SELECT name, price FROM products WHERE id = '{{id_pen}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].name" == "Pen"
jsonpath "$[0].price" == 200

# Refused: a negative price, an empty name, a price that is not a number, an
# unknown id. None of them writes anything.
POST http://{{host}}/products
Content-Type: application/json
{"name": "Free money", "price": -1}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "price"

POST http://{{host}}/products
Content-Type: application/json
{"name": "", "price": 1}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "name"

POST http://{{host}}/products
Content-Type: application/json
{"name": "Odd", "price": "many"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

GET http://{{host}}/products/00000000-0000-4000-8000-000000000000
HTTP 404
[Asserts]
jsonpath "$.code" == "not_found"

# Delete.
DELETE http://{{host}}/products/{{id_pen}}
HTTP 204

GET http://{{host}}/products/{{id_pen}}
HTTP 404

QUERY http://{{stend_host}}/api/querier
```
SELECT name FROM products
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "Notebook"
