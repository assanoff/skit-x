# =============================================================================
# import · the size of a batch and the length of its name
#
# docs/swagger.yaml, ImportWidgetsReq: widgets maxItems 1000; the batch "name"
# maxLength 200. One over either is refused, and refused means nothing queued.
# (The limit on the number of widgets that an administrator can lower is in
# 07.admin-settings.)
# =============================================================================

# 1001 widgets: one over the maximum. The body is a fixture, too big to write
# here (fixtures/README.md).
POST http://{{host}}/widgets/import
Content-Type: application/json
file,fixtures/import-1001-widgets.json;
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "widgets"

# A batch name of 201 characters.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"name": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "widgets": [{"name": "named-batch-refused"}]}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "name"

# A batch name of 200 characters: the boundary, accepted.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"name": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa", "widgets": [{"name": "named-batch-accepted"}]}
HTTP 202
[Asserts]
jsonpath "$.count" == 1

# Only the widget of the accepted batch arrives.
QUERY http://{{stend_host}}/api/querier
[Options]
retry: 30
retry-interval: 200ms
```
SELECT name FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].name" == "named-batch-accepted"

GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 1
