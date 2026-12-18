# =============================================================================
# webhook · 429 is retried, and Retry-After is honored
#
# config help of skit-x: "retries 429/503 with backoff"; "honors Retry-After".
# The stub "hook-429-" answers 429 with "Retry-After: 1" every time. With 4
# maximum attempts the receiver sees 4 requests, and because every pause is the
# 1 second the receiver asked for (more than the 200 ms of the backoff), the
# first and the last attempt are at least 2.9 s apart.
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
{"name": "hook-429-retried"}
HTTP 201
[Captures]
id: jsonpath "$.id"

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
status: 429
[Options]
retry: 40
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count == 4
[Captures]
t0: jsonpath "$[0].request.date"
t3: jsonpath "$[3].request.date"

QUERY http://{{stend_host}}/api/querier
```
SELECT extract(epoch FROM ('{{t3}}'::timestamptz - '{{t0}}'::timestamptz)) * 1000 >= 2900 AS honored
```
HTTP 200
[Asserts]
jsonpath "$[0].honored" == true

GET http://{{host}}/widgets/{{id}}
HTTP 200
