# =============================================================================
# list · paging
#
# The list is one page at a time: ?page= is 1-based (proto/widget/v1/widget.proto,
# ListWidgetsRequest), the default page size is 10 and the answer says how many
# widgets and pages there are. 25 widgets "w-01" .. "w-25", created one second
# apart, give pages of 10, 10 and 5, newest first. The size parameter of the REST
# list is not in docs/swagger.yaml (a question); the gateway one is in
# 06.gateway-paging.
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {
      "id": "5eed0000-0000-4000-8000-000000000001",
      "name": "w-01",
      "created_at": "2026-02-01T10:00:01Z",
      "updated_at": "2026-02-01T10:00:01Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000002",
      "name": "w-02",
      "created_at": "2026-02-01T10:00:02Z",
      "updated_at": "2026-02-01T10:00:02Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000003",
      "name": "w-03",
      "created_at": "2026-02-01T10:00:03Z",
      "updated_at": "2026-02-01T10:00:03Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000004",
      "name": "w-04",
      "created_at": "2026-02-01T10:00:04Z",
      "updated_at": "2026-02-01T10:00:04Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000005",
      "name": "w-05",
      "created_at": "2026-02-01T10:00:05Z",
      "updated_at": "2026-02-01T10:00:05Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000006",
      "name": "w-06",
      "created_at": "2026-02-01T10:00:06Z",
      "updated_at": "2026-02-01T10:00:06Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000007",
      "name": "w-07",
      "created_at": "2026-02-01T10:00:07Z",
      "updated_at": "2026-02-01T10:00:07Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000008",
      "name": "w-08",
      "created_at": "2026-02-01T10:00:08Z",
      "updated_at": "2026-02-01T10:00:08Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000009",
      "name": "w-09",
      "created_at": "2026-02-01T10:00:09Z",
      "updated_at": "2026-02-01T10:00:09Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000010",
      "name": "w-10",
      "created_at": "2026-02-01T10:00:10Z",
      "updated_at": "2026-02-01T10:00:10Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000011",
      "name": "w-11",
      "created_at": "2026-02-01T10:00:11Z",
      "updated_at": "2026-02-01T10:00:11Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000012",
      "name": "w-12",
      "created_at": "2026-02-01T10:00:12Z",
      "updated_at": "2026-02-01T10:00:12Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000013",
      "name": "w-13",
      "created_at": "2026-02-01T10:00:13Z",
      "updated_at": "2026-02-01T10:00:13Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000014",
      "name": "w-14",
      "created_at": "2026-02-01T10:00:14Z",
      "updated_at": "2026-02-01T10:00:14Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000015",
      "name": "w-15",
      "created_at": "2026-02-01T10:00:15Z",
      "updated_at": "2026-02-01T10:00:15Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000016",
      "name": "w-16",
      "created_at": "2026-02-01T10:00:16Z",
      "updated_at": "2026-02-01T10:00:16Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000017",
      "name": "w-17",
      "created_at": "2026-02-01T10:00:17Z",
      "updated_at": "2026-02-01T10:00:17Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000018",
      "name": "w-18",
      "created_at": "2026-02-01T10:00:18Z",
      "updated_at": "2026-02-01T10:00:18Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000019",
      "name": "w-19",
      "created_at": "2026-02-01T10:00:19Z",
      "updated_at": "2026-02-01T10:00:19Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000020",
      "name": "w-20",
      "created_at": "2026-02-01T10:00:20Z",
      "updated_at": "2026-02-01T10:00:20Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000021",
      "name": "w-21",
      "created_at": "2026-02-01T10:00:21Z",
      "updated_at": "2026-02-01T10:00:21Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000022",
      "name": "w-22",
      "created_at": "2026-02-01T10:00:22Z",
      "updated_at": "2026-02-01T10:00:22Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000023",
      "name": "w-23",
      "created_at": "2026-02-01T10:00:23Z",
      "updated_at": "2026-02-01T10:00:23Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000024",
      "name": "w-24",
      "created_at": "2026-02-01T10:00:24Z",
      "updated_at": "2026-02-01T10:00:24Z"
    },
    {
      "id": "5eed0000-0000-4000-8000-000000000025",
      "name": "w-25",
      "created_at": "2026-02-01T10:00:25Z",
      "updated_at": "2026-02-01T10:00:25Z"
    }
  ]
}
HTTP 200

# Page 1: the 10 newest.
GET http://{{host}}/widgets
[QueryStringParams]
page: 1
HTTP 200
[Asserts]
jsonpath "$.data.pagination.current_page" == 1
jsonpath "$.data.pagination.total_items" == 25
jsonpath "$.data.pagination.total_pages" == 3
jsonpath "$.data.pagination.limit" == 10
jsonpath "$.data.items" count == 10
jsonpath "$.data.items[0].name" == "w-25"
jsonpath "$.data.items[9].name" == "w-16"

# Page 2: the next 10.
GET http://{{host}}/widgets
[QueryStringParams]
page: 2
HTTP 200
[Asserts]
jsonpath "$.data.pagination.current_page" == 2
jsonpath "$.data.pagination.total_items" == 25
jsonpath "$.data.pagination.total_pages" == 3
jsonpath "$.data.pagination.limit" == 10
jsonpath "$.data.items" count == 10
jsonpath "$.data.items[0].name" == "w-15"
jsonpath "$.data.items[9].name" == "w-06"

# Page 3: the last 5.
GET http://{{host}}/widgets
[QueryStringParams]
page: 3
HTTP 200
[Asserts]
jsonpath "$.data.pagination.current_page" == 3
jsonpath "$.data.pagination.total_items" == 25
jsonpath "$.data.pagination.total_pages" == 3
jsonpath "$.data.pagination.limit" == 10
jsonpath "$.data.items" count == 5
jsonpath "$.data.items[0].name" == "w-05"
jsonpath "$.data.items[4].name" == "w-01"

# A page past the end: no items, the totals stay.
GET http://{{host}}/widgets
[QueryStringParams]
page: 4
HTTP 200
[Asserts]
jsonpath "$.data.pagination.current_page" == 4
jsonpath "$.data.pagination.total_items" == 25
jsonpath "$.data.pagination.total_pages" == 3
jsonpath "$.data.pagination.limit" == 10
jsonpath "$.data.items" count == 0

# No page given is page 1.
GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.pagination.current_page" == 1
jsonpath "$.data.items[0].name" == "w-25"
