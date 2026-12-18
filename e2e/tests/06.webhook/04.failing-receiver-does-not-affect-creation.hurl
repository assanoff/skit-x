# =============================================================================
# webhook · whatever the receiver answers, creating the widget succeeds
#
# config help of skit-x: "a delivery error ... is logged ... but does not affect
# the producer". The stub (mocks/mocks.yml) answers by the widget name: 503, 429
# with Retry-After, 500 and 400. Each widget is created, can be read and is in
# the table.
# =============================================================================

# A clean receiver: forget the history of other files, then bring back the stub
# of this suite (mocks/mocks.yml). Proxies enabled: a file that failed with a
# proxy switched off must not break the next one.
POST http://{{stend_host}}/api/mockserver/api/reset
HTTP 200

POST http://{{stend_host}}/api/mockserver/mocks/reload
HTTP 200

POST http://{{toxiproxy_host}}/reset
HTTP 204

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "hook-503-creation"}
HTTP 201
[Captures]
id503: jsonpath "$.id"

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "hook-429-creation"}
HTTP 201
[Captures]
id429: jsonpath "$.id"

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "hook-500-creation"}
HTTP 201
[Captures]
id500: jsonpath "$.id"

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "hook-400-creation"}
HTTP 201
[Captures]
id400: jsonpath "$.id"

GET http://{{host}}/widgets/{{id503}}
HTTP 200
[Asserts]
jsonpath "$.name" == "hook-503-creation"

GET http://{{host}}/widgets/{{id429}}
HTTP 200

GET http://{{host}}/widgets/{{id500}}
HTTP 200

GET http://{{host}}/widgets/{{id400}}
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets WHERE name LIKE 'hook-%-creation'
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 4

# The receiver did get its calls: the failures were real, not an empty history.
GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$[*].response.status" includes 503
jsonpath "$[*].response.status" includes 429
jsonpath "$[?(@.response.status == 500)].request.body.name" == "hook-500-creation"
jsonpath "$[?(@.response.status == 400)].request.body.name" == "hook-400-creation"
