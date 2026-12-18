# =============================================================================
# webhook · 503 is retried with backoff, up to the maximum of attempts
#
# config help of skit-x: "a resilient HTTP client that retries 429/503 with
# backoff"; WEBHOOK_MAX_ATTEMPTS "max delivery attempts (retries on 429/503)"
# = 4 here; WEBHOOK_TIMEOUT "per-attempt timeout" = 1s; first retry delay 200ms
# (WEBHOOK_BACKOFF_BASE), cap 1s. A receiver that answers 503 every time
# (stub "hook-503-") must see exactly 4 requests, the first retry about 200 ms
# after the first attempt. No fifth request ever follows: no hidden retries.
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
{"name": "hook-503-retried"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# Wait for the fourth attempt.
GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
status: 503
[Options]
retry: 30
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count == 4
jsonpath "$[0].request.body.id" == "{{id}}"
jsonpath "$[3].request.body.id" == "{{id}}"
[Captures]
t0: jsonpath "$[0].request.date"
t1: jsonpath "$[1].request.date"

# The first retry waited about the base delay (200 ms): at least 150 ms. The
# arithmetic is done by PostgreSQL, through the querier.
QUERY http://{{stend_host}}/api/querier
```
SELECT extract(epoch FROM ('{{t1}}'::timestamptz - '{{t0}}'::timestamptz)) * 1000 >= 150 AS backed_off
```
HTTP 200
[Asserts]
jsonpath "$[0].backed_off" == true

# After the schedule has run out (at most 1 + 0.2 + 0.4 + 0.8 s) nothing more
# arrives.
GET http://{{stend_host}}/api/sleep?pause=2
HTTP 200

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
HTTP 200
[Asserts]
jsonpath "$" count == 4

# The widget was created all the same.
GET http://{{host}}/widgets/{{id}}
HTTP 200
