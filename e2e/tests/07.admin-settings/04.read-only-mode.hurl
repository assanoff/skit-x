# =============================================================================
# settings · read_only stops every write and leaves every read
#
# docs/swagger.yaml: PUT /admin/widget-settings sets read_only. By its name the
# switch freezes the catalogue: create, update, delete and import are refused,
# reading still works. The document lists no such refusal; the service answers
# 503 "unavailable" (a question to the spec). A refused write changes nothing and
# sends no webhook; switching read_only off brings the writes back.
# =============================================================================

POST http://{{stend_host}}/api/mockserver/api/reset
HTTP 200

POST http://{{stend_host}}/api/mockserver/mocks/reload
HTTP 200

POST http://{{toxiproxy_host}}/reset
HTTP 204

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1000}
HTTP 200

# A widget created while writes are still allowed.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "frozen-widget", "description": "before the freeze"}
HTTP 201
[Captures]
id: jsonpath "$.id"

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": true, "import_limit": 1000}
HTTP 200
[Asserts]
jsonpath "$.read_only" == true

# Writes are refused.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "refused-widget"}
HTTP 503
[Asserts]
jsonpath "$.code" == "unavailable"

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "renamed-while-frozen"}
HTTP 503

DELETE http://{{host}}/widgets/{{id}}
HTTP 503

POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": [{"name": "imported-while-frozen"}]}
HTTP 503

# Reads work.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "frozen-widget"
jsonpath "$.description" == "before the freeze"

GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.pagination.total_items" == 1

GET http://{{host}}/admin/widget-settings
HTTP 200
[Asserts]
jsonpath "$.read_only" == true

# The table is as it was: one widget, untouched.
GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT id, name, description FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "frozen-widget"
jsonpath "$[0].description" == "before the freeze"

# Only the creation before the freeze was announced to the receiver.
GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].request.body.name" == "frozen-widget"

# Writes are back when read_only is off.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1000}
HTTP 200

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "after-the-freeze"}
HTTP 201

PUT http://{{host}}/widgets/{{id}}
Content-Type: application/json
{"name": "renamed-after-the-freeze"}
HTTP 200
