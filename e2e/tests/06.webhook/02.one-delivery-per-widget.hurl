# =============================================================================
# webhook · one delivery for each created widget, whichever way it was created
#
# config help of skit-x: "POSTs each created widget to URL". Three widgets (two
# through the REST API, one through the gRPC gateway) give three deliveries with
# three different ids - not fewer, not doubled.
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
{"name": "one-of-three"}
HTTP 201
[Captures]
id1: jsonpath "$.id"

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "two-of-three"}
HTTP 201
[Captures]
id2: jsonpath "$.id"

# The gateway of the gRPC API creates the same widgets.
POST http://{{gateway_host}}/v1/widgets
Content-Type: application/json
{"name": "three-of-three"}
HTTP 200
[Captures]
id3: jsonpath "$.widget.id"

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count == 3
jsonpath "$[?(@.request.body.id == '{{id1}}')].request.body.name" == "one-of-three"
jsonpath "$[?(@.request.body.id == '{{id2}}')].request.body.name" == "two-of-three"
jsonpath "$[?(@.request.body.id == '{{id3}}')].request.body.name" == "three-of-three"
