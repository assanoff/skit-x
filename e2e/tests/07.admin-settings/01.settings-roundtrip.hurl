# =============================================================================
# settings · what an administrator saves is what is read, and is kept
#
# docs/swagger.yaml, /admin/widget-settings: GET the settings, PUT "the whole
# settings" (read_only, import_limit). The service keeps them in the table
# "settings" (found with the querier), so they survive a restart.
# =============================================================================

# A known start.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1000}
HTTP 200

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 25}
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.read_only" == false
jsonpath "$.import_limit" == 25

GET http://{{host}}/admin/widget-settings
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.read_only" == false
jsonpath "$.import_limit" == 25

# In the table, as a JSON document.
QUERY http://{{stend_host}}/api/querier
```
SELECT (value->>'import_limit')::int AS import_limit, (value->>'read_only')::boolean AS read_only
FROM settings WHERE name = 'widgets'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].import_limit" == 25
jsonpath "$[0].read_only" == false

# The boundaries of import_limit, 1 and 1000, are valid.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1}
HTTP 200
[Asserts]
jsonpath "$.import_limit" == 1

# Defaults back.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1000}
HTTP 200
[Asserts]
jsonpath "$.import_limit" == 1000

GET http://{{host}}/admin/widget-settings
HTTP 200
[Asserts]
jsonpath "$.read_only" == false
jsonpath "$.import_limit" == 1000
