# =============================================================================
# webhook · a slow receiver is given up on after the timeout
#
# config help of skit-x: WEBHOOK_TIMEOUT "per-attempt timeout for webhook
# delivery" = 1s in this stand. The stub "hook-slow-" answers after 3 s. The
# create request must not wait for those 3 s: it ends about when the timeout
# does, the widget is created, and the next widget goes through normally.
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
{"name": "hook-slow-widget"}
HTTP 201
[Captures]
id: jsonpath "$.id"
[Asserts]
duration < 2500

# The receiver was called (it is the receiver that was slow, not the service
# that did not try).
GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count >= 1
jsonpath "$[0].request.body.id" == "{{id}}"

GET http://{{host}}/widgets/{{id}}
HTTP 200

# The service is not stuck: the next widget is delivered at once.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "after-the-slow-one"}
HTTP 201
[Captures]
id2: jsonpath "$.id"
[Asserts]
duration < 1000

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
status: 200
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$[?(@.request.body.id == '{{id2}}')].request.body.name" == "after-the-slow-one"
