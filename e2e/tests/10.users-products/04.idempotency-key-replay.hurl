# =============================================================================
# products · the same Idempotency-Key is answered once, a new key is a new request
#
# Source: QA practice (the common REST convention for POST: a retry carrying
# the same Idempotency-Key gets the answer of the first request and creates
# nothing twice). The product routes are the ones the service puts behind its
# idempotency guard (widgets and users do not take the key). The header is not
# in docs/swagger.yaml (a question to the spec).
#
# The keys are fresh for every run (the store keeps them in memory while the
# service lives), so they are drawn from the database.
# =============================================================================

QUERY http://{{stend_host}}/api/querier
```
SELECT gen_random_uuid()::text AS key_a, gen_random_uuid()::text AS key_b
```
HTTP 200
[Captures]
key_a: jsonpath "$[0].key_a"
key_b: jsonpath "$[0].key_b"

# Two different keys are two different requests: two products, even with the
# same content.
POST http://{{host}}/products
Content-Type: application/json
Idempotency-Key: {{key_a}}
{"name": "Pen", "price": 150}
HTTP 201
[Captures]
id_a: jsonpath "$.id"

POST http://{{host}}/products
Content-Type: application/json
Idempotency-Key: {{key_b}}
{"name": "Pen", "price": 150}
HTTP 201
[Captures]
id_b: jsonpath "$.id"
[Asserts]
jsonpath "$.id" != "{{id_a}}"

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM products
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 2

# The repeat of the first request (a client that did not see the answer): the
# answer of the first one again, the same product, and no third row.
POST http://{{host}}/products
Content-Type: application/json
Idempotency-Key: {{key_a}}
{"name": "Pen", "price": 150}
HTTP 201
[Asserts]
jsonpath "$.id" == "{{id_a}}"
jsonpath "$.name" == "Pen"
jsonpath "$.price" == 150

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM products
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 2
