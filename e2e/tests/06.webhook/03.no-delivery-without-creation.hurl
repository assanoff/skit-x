# =============================================================================
# webhook · nothing is sent when no widget is created
#
# config help of skit-x: the event is widget.created. A refused create, an
# update, a delete, a read and a row put into the table with the querier are not
# creations, so the receiver hears nothing. The proof is a control widget at the
# end: when it arrives, it is the only delivery in the history.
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

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [{
    "id": "5eed0000-0000-4000-8000-000000000001",
    "name": "seeded-quietly",
    "created_at": "2026-01-01T10:00:00Z",
    "updated_at": "2026-01-01T10:00:00Z"
  }]
}
HTTP 200

# Refused creates: invalid, and a taken name.
POST http://{{host}}/widgets
Content-Type: application/json
{"description": "no name"}
HTTP 400

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "seeded-quietly"}
HTTP 409

# Update, read, list, delete.
PUT http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000001
Content-Type: application/json
{"description": "updated quietly"}
HTTP 200

GET http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000001
HTTP 200

GET http://{{host}}/widgets
HTTP 200

DELETE http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000001
HTTP 204

# The control: a real creation.
POST http://{{host}}/widgets
Content-Type: application/json
{"name": "control-widget"}
HTTP 201

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
[Options]
retry: 25
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$" count >= 1
jsonpath "$[0].request.body.name" == "control-widget"

# A short pause to let a late delivery show itself, then the same count.
GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

GET http://{{stend_host}}/api/mockserver/api/history
[QueryStringParams]
path: ^/hooks/widget-created$
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].request.body.name" == "control-widget"
