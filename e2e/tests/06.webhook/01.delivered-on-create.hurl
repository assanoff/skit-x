# =============================================================================
# webhook · a created widget is delivered to the receiver
#
# config help of skit-x: WEBHOOK_URL "webhook endpoint receiving widget.created
# notifications"; "an in-process eventbus consumer POSTs each created widget to
# URL". The receiver here is stend's mock server, reached through toxiproxy; its
# history tells what arrived.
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
{"name": "delivered-widget", "description": "sent to the receiver"}
HTTP 201
[Captures]
id: jsonpath "$.id"
created_at: jsonpath "$.created_at"

# Delivery runs beside the create request, so the test waits for the history
# with retry and never with a fixed sleep.
GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].request.method" == "POST"
jsonpath "$[0].request.headers['Content-Type'][0]" == "application/json"
# What the receiver got is the widget the client got.
jsonpath "$[0].request.body.id" == "{{id}}"
jsonpath "$[0].request.body.name" == "delivered-widget"
jsonpath "$[0].request.body.description" == "sent to the receiver"
jsonpath "$[0].request.body.created_at" == "{{created_at}}"
# The receiver accepted it.
jsonpath "$[0].response.status" == 200

# The widget is stored: the notification is about a fact.
QUERY http://{{stend_host}}/api/querier
```
SELECT name FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
