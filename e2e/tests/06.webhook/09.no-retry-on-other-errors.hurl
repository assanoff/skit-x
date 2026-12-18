# =============================================================================
# webhook · only 429 and 503 are retried
#
# config help of skit-x: "retries 429/503". A receiver that answers 400 or 500
# is asked once: no hidden retries. The stub answers 400 for "hook-400-" and 500
# for "hook-500-" names.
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
{"name": "hook-400-once"}
HTTP 201

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "hook-500-once"}
HTTP 201

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count >= 2

# Wait out the whole retry schedule of a retried error (a little under 2 s):
# had the service retried 400 or 500, the extra requests would be here by now.
GET http://{{stend_host}}/api/sleep?pause=2
HTTP 200

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
status: 400
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].request.body.name" == "hook-400-once"

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
status: 500
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].request.body.name" == "hook-500-once"
