# =============================================================================
# webhook · a receiver that fails once gets the widget on the retry
#
# config help of skit-x: retries on 503. The file stub accepts every name that
# does not start with "hook-". The test puts a mock of its own on top (newer
# mocks are checked first) that answers 503 ONCE for names starting with
# "flaky-", then falls through to the stub: the first attempt fails, the second
# is accepted. The mock server's verification then confirms that the one-time
# mock was used exactly once.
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

POST http://{{stend_host}}/api/mockserver/api/mocks
Content-Type: application/json
{
  "request": {
    "method": "POST",
    "path": "/hooks/widget-created",
    "body": {"name": {"matcher": "ShouldStartWith", "value": "flaky-"}}
  },
  "response": {
    "status": 503,
    "headers": {"Content-Type": "application/json"},
    "body": "{\"error\": \"once\"}"
  },
  "context": {"times": 1}
}
HTTP 200

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "flaky-widget"}
HTTP 201
[Captures]
id: jsonpath "$.id"

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count == 2
jsonpath "$[0].response.status" == 503
jsonpath "$[1].response.status" == 200
jsonpath "$[0].request.body.id" == "{{id}}"
jsonpath "$[1].request.body.id" == "{{id}}"
[Captures]
t0: jsonpath "$[0].request.date"
t1: jsonpath "$[1].request.date"

# The retry came after a pause, not at once.
QUERY http://{{stend_host}}/api/querier
```
SELECT extract(epoch FROM ('{{t1}}'::timestamptz - '{{t0}}'::timestamptz)) * 1000 >= 150 AS backed_off
```
HTTP 200
[Asserts]
jsonpath "$[0].backed_off" == true

# The one-time mock fired exactly once.
POST http://{{stend_host}}/api/mockserver/api/sessions/verify
HTTP 200
[Asserts]
jsonpath "$.mocks.verified" == true
