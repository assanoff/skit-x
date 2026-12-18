# =============================================================================
# list · keyset (cursor) paging walks every widget once, newest first
#
# Source: migration 0010_widgets_keyset_index.sql: the index backs keyset
# pagination "(created_at, id) < (:after_ts, :after_id) ORDER BY created_at DESC,
# id DESC". The route GET /widgets/cursor and its query parameters (limit,
# cursor) and the answer ({data: {items, next}}) are not in docs/swagger.yaml
# (a question to the spec). The last page has no "next".
#
# Seven widgets w-1 .. w-7, one second apart, except w-4 and w-5, which share
# one creation time: the id decides there (the larger id first).
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {"id": "c0c00000-0000-4000-8000-000000000001", "name": "w-1", "created_at": "2026-03-01T10:00:01Z", "updated_at": "2026-03-01T10:00:01Z"},
    {"id": "c0c00000-0000-4000-8000-000000000002", "name": "w-2", "created_at": "2026-03-01T10:00:02Z", "updated_at": "2026-03-01T10:00:02Z"},
    {"id": "c0c00000-0000-4000-8000-000000000003", "name": "w-3", "created_at": "2026-03-01T10:00:03Z", "updated_at": "2026-03-01T10:00:03Z"},
    {"id": "c0c00000-0000-4000-8000-000000000004", "name": "w-4", "created_at": "2026-03-01T10:00:04Z", "updated_at": "2026-03-01T10:00:04Z"},
    {"id": "c0c00000-0000-4000-8000-000000000005", "name": "w-5", "created_at": "2026-03-01T10:00:04Z", "updated_at": "2026-03-01T10:00:04Z"},
    {"id": "c0c00000-0000-4000-8000-000000000006", "name": "w-6", "created_at": "2026-03-01T10:00:06Z", "updated_at": "2026-03-01T10:00:06Z"},
    {"id": "c0c00000-0000-4000-8000-000000000007", "name": "w-7", "created_at": "2026-03-01T10:00:07Z", "updated_at": "2026-03-01T10:00:07Z"}
  ]
}
HTTP 200

# Page 1: the three newest, and a cursor to continue.
GET http://{{host}}/widgets/cursor
[QueryStringParams]
limit: 3
HTTP 200
[Captures]
cursor1: jsonpath "$.data.next"
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.data.items" count == 3
jsonpath "$.data.items[0].name" == "w-7"
jsonpath "$.data.items[1].name" == "w-6"
jsonpath "$.data.items[2].name" == "w-5"
jsonpath "$.data.next" isString

# A newer widget appears between the pages. Keyset paging does not shift: the
# next page continues after w-5 and does not repeat it (offset paging would).
POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {"id": "c0c00000-0000-4000-8000-000000000008", "name": "w-8-late", "created_at": "2026-03-01T10:00:08Z", "updated_at": "2026-03-01T10:00:08Z"}
  ]
}
HTTP 200

# Page 2: w-5 was the last of page 1 and shares its time with w-4.
GET http://{{host}}/widgets/cursor
[QueryStringParams]
limit: 3
cursor: {{cursor1}}
HTTP 200
[Captures]
cursor2: jsonpath "$.data.next"
[Asserts]
jsonpath "$.data.items" count == 3
jsonpath "$.data.items[0].name" == "w-4"
jsonpath "$.data.items[1].name" == "w-3"
jsonpath "$.data.items[2].name" == "w-2"
jsonpath "$.data.next" isString

# Page 3: the last widget; no cursor any more.
GET http://{{host}}/widgets/cursor
[QueryStringParams]
limit: 3
cursor: {{cursor2}}
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 1
jsonpath "$.data.items[0].name" == "w-1"
jsonpath "$.data.next" not exists

# Without a cursor the walk starts from the newest again, and sees the new one.
GET http://{{host}}/widgets/cursor
[QueryStringParams]
limit: 2
HTTP 200
[Asserts]
jsonpath "$.data.items[0].name" == "w-8-late"
jsonpath "$.data.items[1].name" == "w-7"
