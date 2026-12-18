# =============================================================================
# list · the gRPC gateway pages by page and page_size
#
# proto/widget/v1/widget.proto, ListWidgets: "1-based page number and page size;
# both default server-side when unset. Over the gateway these map to ?page= and
# ?page_size= query parameters." The gateway answers on its own port, as JSON
# with the field names of the proto (createdAt, not created_at). Five widgets
# g-1 .. g-5, created one second apart, newest first.
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {
      "id": "5eed0000-0000-4000-8000-000000000001",
      "name": "g-1",
      "created_at": "2026-02-01T10:00:01Z",
      "updated_at": "2026-02-01T10:00:01Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000002",
      "name": "g-2",
      "created_at": "2026-02-01T10:00:02Z",
      "updated_at": "2026-02-01T10:00:02Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000003",
      "name": "g-3",
      "created_at": "2026-02-01T10:00:03Z",
      "updated_at": "2026-02-01T10:00:03Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000004",
      "name": "g-4",
      "created_at": "2026-02-01T10:00:04Z",
      "updated_at": "2026-02-01T10:00:04Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000005",
      "name": "g-5",
      "created_at": "2026-02-01T10:00:05Z",
      "updated_at": "2026-02-01T10:00:05Z"
    }
  ]
}
HTTP 200

# Pages of two: g-5 g-4 | g-3 g-2 | g-1 | nothing.
GET http://{{gateway_host}}/v1/widgets
[QueryStringParams]
page: 1
page_size: 2
HTTP 200
[Asserts]
jsonpath "$.widgets" count == 2
jsonpath "$.widgets[0].name" == "g-5"
jsonpath "$.widgets[1].name" == "g-4"

GET http://{{gateway_host}}/v1/widgets
[QueryStringParams]
page: 2
page_size: 2
HTTP 200
[Asserts]
jsonpath "$.widgets" count == 2
jsonpath "$.widgets[0].name" == "g-3"
jsonpath "$.widgets[1].name" == "g-2"

GET http://{{gateway_host}}/v1/widgets
[QueryStringParams]
page: 3
page_size: 2
HTTP 200
[Asserts]
jsonpath "$.widgets" count == 1
jsonpath "$.widgets[0].name" == "g-1"

GET http://{{gateway_host}}/v1/widgets
[QueryStringParams]
page: 4
page_size: 2
HTTP 200
[Asserts]
jsonpath "$.widgets[0]" not exists

# The widget carries the proto's fields.
GET http://{{gateway_host}}/v1/widgets
[QueryStringParams]
page: 1
page_size: 1
HTTP 200
[Asserts]
jsonpath "$.widgets[0].id" == "5eed0000-0000-4000-8000-000000000005"
jsonpath "$.widgets[0].createdAt" == "2026-02-01T10:00:05Z"
