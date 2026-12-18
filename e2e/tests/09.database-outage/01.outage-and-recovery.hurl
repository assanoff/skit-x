# =============================================================================
# database outage · the service reports it, refuses the work, and recovers
#
# Source: QA practice (a dependency that is unreachable); docs/swagger.yaml lists
# no answer for it (a question to the spec). skit-x serves /healthz (liveness:
# the process is alive) and /readyz (readiness: "pings the dependencies") on its
# technical port; the smoke test shows the pair. The database is taken away with
# the toxiproxy proxy "postgres", which sits between the app and PostgreSQL.
#
# The proxy is switched off in the middle and must be on at the end, whatever
# happens. So the requests made during the outage accept any status and only
# capture it; the proxy is switched on; and only then everything is asserted.
# =============================================================================

# Proxies enabled: a file that failed with a proxy switched off must not break
# this one.
POST http://{{toxiproxy_host}}/reset
HTTP 204

# A widget made while the database is there.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "before-the-outage"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# The database is gone.
POST http://{{toxiproxy_host}}/proxies/postgres
Content-Type: application/json
{"enabled": false}
HTTP 200

GET http://{{debug_host}}/healthz
HTTP *
[Captures]
live_status: status

GET http://{{debug_host}}/readyz
HTTP *
[Captures]
ready_status: status
ready_postgres: jsonpath "$.checks.postgres"

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "during-the-outage"}
HTTP *
[Captures]
create_status: status
create_ms: duration

GET http://{{host}}/widgets/{{id}}
HTTP *
[Captures]
read_status: status
read_ms: duration

# The database is back.
POST http://{{toxiproxy_host}}/proxies/postgres
Content-Type: application/json
{"enabled": true}
HTTP 200

# Readiness is back (give the pool a moment to reconnect).
GET http://{{debug_host}}/readyz
[Options]
retry: 10
retry-interval: 300ms
HTTP 200
[Asserts]
jsonpath "$.status" == "ok"
jsonpath "$.checks.postgres" == "ok"

# What was captured during the outage. Liveness stayed up, readiness said no
# and named the database; the work was refused as a server-side failure (not
# "not found", not "created"), and quickly.
GET http://{{debug_host}}/healthz
HTTP 200
[Asserts]
variable "live_status" == 200
variable "ready_status" == 503
variable "ready_postgres" != "ok"
variable "create_status" >= 500
variable "create_status" < 600
variable "create_ms" < 5000
variable "read_status" >= 500
variable "read_status" < 600
variable "read_ms" < 5000

# After it: the old widget is served, the refused one was not stored, and the
# same widget can be created now.
GET http://{{host}}/widgets/{{id}}
[Options]
retry: 10
retry-interval: 300ms
HTTP 200
[Asserts]
jsonpath "$.name" == "before-the-outage"

QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM widgets WHERE name = 'during-the-outage'
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 0

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "during-the-outage"}
HTTP 201
