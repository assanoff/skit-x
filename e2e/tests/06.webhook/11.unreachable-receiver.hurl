# =============================================================================
# webhook · an unreachable receiver does not stop widgets from being created
#
# config help of skit-x: a delivery error does not affect the producer. The
# test switches the toxiproxy proxy "webhook" off, so the connection to the
# receiver is refused. Widgets are created all the same; when the proxy is back,
# the next widget is delivered.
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

POST http://{{toxiproxy_host}}/proxies/webhook
Content-Type: application/json
{"enabled": false}
HTTP 200

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "created-while-offline"}
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
duration < 3000

GET http://{{host}}/widgets/{{id}}
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets WHERE name = 'created-while-offline'
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 1

# Nothing could have reached the receiver.
GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
HTTP 200
[Asserts]
jsonpath "$" count == 0

# The receiver is back.
POST http://{{toxiproxy_host}}/proxies/webhook
Content-Type: application/json
{"enabled": true}
HTTP 200

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "created-when-back"}
HTTP 201
[Captures]
id2: jsonpath "$.id"

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$[?(@.request.body.id == '{{id2}}')].request.body.name" == "created-when-back"
