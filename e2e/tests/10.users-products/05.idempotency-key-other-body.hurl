# =============================================================================
# products · the same Idempotency-Key with another request is refused
#
# Source: QA practice (a key names one request; reusing it for different
# content is a client error, 4xx, and nothing is created: the convention of
# Stripe and of the IETF Idempotency-Key draft). Not in docs/swagger.yaml (a
# question). Only the product routes take the key.
# =============================================================================

QUERY http://{{stend_host}}/api/querier
```
SELECT gen_random_uuid()::text AS key
```
HTTP 200
[Captures]
key: jsonpath "$[0].key"

POST http://{{host}}/products
Content-Type: application/json
Idempotency-Key: {{key}}
{"name": "Pen", "price": 150}
HTTP 201

# Same key, another product: not accepted as a success for this request.
POST http://{{host}}/products
Content-Type: application/json
Idempotency-Key: {{key}}
{"name": "Notebook", "price": 900}
HTTP *
[Asserts]
status >= 400
status < 500

QUERY http://{{stend_host}}/api/querier
```
SELECT name FROM products ORDER BY name
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "Pen"
