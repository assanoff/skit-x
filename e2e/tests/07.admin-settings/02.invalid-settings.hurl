# =============================================================================
# settings · invalid settings are refused and change nothing
#
# docs/swagger.yaml, PUT /admin/widget-settings: 400 "invalid argument". The
# import limit is a number from 1 to 1000 (the maximum of one import); the
# document gives no explicit range for it, so the boundaries are a question.
# =============================================================================

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 40}
HTTP 200

# Below the range, above it, negative, of the wrong type, missing, not JSON.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 0}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1001}
HTTP 400

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": -1}
HTTP 400

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": "many"}
HTTP 400

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false}
HTTP 400

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": "yes", "import_limit": 40}
HTTP 400

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
`not json`
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# The settings are what they were.
GET http://{{host}}/admin/widget-settings
HTTP 200
[Asserts]
jsonpath "$.read_only" == false
jsonpath "$.import_limit" == 40

QUERY http://{{stend_host}}/api/querier
```
SELECT (value->>'import_limit')::int AS import_limit FROM settings WHERE name = 'widgets'
```
HTTP 200
[Asserts]
jsonpath "$[0].import_limit" == 40

# Defaults back.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1000}
HTTP 200
