# =============================================================================
# webhook · a failed delivery is logged, a good one is not an error
#
# config help of skit-x: "a delivery error ... is logged". The test reads the log
# of the app container through stend (docker logs) from a moment on and looks
# for an ERROR record that names the webhook URL. The text of the message is the
# service's own and is not pinned. The widget name carries no personal data.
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

# A pause so that a record of an earlier file cannot fall inside the window
# below (the log filter works in whole seconds).
GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT to_char(now() AT TIME ZONE 'UTC', 'YYYY-MM-DD"T"HH24:MI:SS"Z"') AS since
```
HTTP 200
[Captures]
since: jsonpath "$[0].since"

# A delivered widget: no error about the webhook.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "delivered-quietly"}
HTTP 201

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count == 1

GET http://{{stend_host}}/api/docker/logs?service=app&since={{since}}
HTTP 200
[Asserts]
body not matches /"level":"ERROR"[^\n]*hooks\/widget-created/

# A widget the receiver refuses (500): the creation succeeds and the error is
# logged.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "hook-500-logged"}
HTTP 201

GET http://{{stend_host}}/api/docker/logs?service=app&since={{since}}
[Options]
retry: 15
retry-interval: 200ms
HTTP 200
[Asserts]
body matches /"level":"ERROR"[^\n]*hooks\/widget-created/
