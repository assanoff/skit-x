# =============================================================================
# settings · import_limit caps the size of one import
#
# docs/swagger.yaml: PUT /admin/widget-settings sets import_limit; by its name
# it is the most widgets one import may carry (the default, 1000, is the maximum
# of ImportWidgetsReq.widgets). The OpenAPI document does not say what happens
# above it: the test expects the refusal "invalid argument" (400) and nothing
# queued - a question to the spec.
# =============================================================================

PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 2}
HTTP 200

# Three widgets: one over the limit.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": [{"name": "lim-1"}, {"name": "lim-2"}, {"name": "lim-3"}]}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# Two widgets: exactly the limit.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": [{"name": "lim-1"}, {"name": "lim-2"}]}
HTTP 202
[Asserts]
jsonpath "$.count" == 2

QUERY http://{{stend_host}}/api/querier
[Options]
retry: 30
retry-interval: 200ms
```
SELECT name FROM widgets ORDER BY name
```
HTTP 200
[Asserts]
jsonpath "$" count == 2

# The refused batch left nothing: after a pause there are still two.
GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 2

# Defaults back.
PUT http://{{host}}/admin/widget-settings
Content-Type: application/json
{"read_only": false, "import_limit": 1000}
HTTP 200
