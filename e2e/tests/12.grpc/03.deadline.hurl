# =============================================================================
# gRPC · a call over a slow database ends at the deadline of the client
#
# Source: QA practice (a slow dependency). The toxiproxy proxy "postgres" delays
# every answer of the database by 2 s, and the client waits 300 ms. The deadline
# ends the call on both sides: the service gives up as well.
# =============================================================================

# Proxies enabled and without toxics: a file that failed must not break this one.
POST http://{{toxiproxy_host}}/reset
HTTP 204

POST http://{{toxiproxy_host}}/proxies/postgres/toxics
Content-Type: application/json
{"name": "slow", "type": "latency", "attributes": {"latency": 2000}}
HTTP 200

# Only captured: the database must be fast again before anything is asserted.
POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/ListWidgets
x-grpc-timeout: 300ms
HTTP 200
[Captures]
code: jsonpath "$.code"
took_ms: duration

POST http://{{toxiproxy_host}}/reset
HTTP 204

POST http://{{stend_host}}/api/grpc/widget.v1.WidgetService/ListWidgets
[Options]
retry: 10
retry-interval: 300ms
HTTP 200
[Asserts]
jsonpath "$.code" == "OK"
variable "code" == "DEADLINE_EXCEEDED"
variable "took_ms" < 1500
