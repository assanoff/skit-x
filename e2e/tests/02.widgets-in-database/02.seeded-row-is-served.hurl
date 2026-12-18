# =============================================================================
# database · what is seeded in the table is what the API reads
#
# The querier writes rows the way a migration or another service would. The API
# reads the table on every request, so the rows are served at once. Values keep
# their characters (Cyrillic, emoji) and their timestamps.
# =============================================================================

POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [
    {
      "id": "5eed0000-0000-4000-8000-000000000001",
      "name": "Виджет 😀",
      "description": "Посеян через querier",
      "created_at": "2026-03-01T09:30:00Z",
      "updated_at": "2026-03-02T10:45:00Z"
    }
  ]
}
HTTP 200
[Asserts]
jsonpath "$.status" == "ok"
jsonpath "$.rows_affected" == 1

# A second row without a description (every row of one insert has the keys of
# the first, so it is a separate insert).
POST http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "insert",
  "table": "widgets",
  "rows": [{
    "id": "5eed0000-0000-4000-8000-000000000002",
    "name": "plain-seeded",
    "created_at": "2026-03-03T00:00:00Z",
    "updated_at": "2026-03-03T00:00:00Z"
  }]
}
HTTP 200

# By id: every field as it was seeded.
GET http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000001
HTTP 200
[Asserts]
jsonpath "$.id" == "5eed0000-0000-4000-8000-000000000001"
jsonpath "$.name" == "Виджет 😀"
jsonpath "$.description" == "Посеян через querier"
jsonpath "$.created_at" == "2026-03-01T09:30:00Z"
jsonpath "$.updated_at" == "2026-03-02T10:45:00Z"

# The column default applies to a row seeded without a description.
GET http://{{host}}/widgets/5eed0000-0000-4000-8000-000000000002
HTTP 200
[Asserts]
jsonpath "$.description" == ""

# In the list, both rows.
GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.items" count == 2
jsonpath "$.data.pagination.total_items" == 2
jsonpath "$.data.items[?(@.name == 'plain-seeded')].id" == "5eed0000-0000-4000-8000-000000000002"

# In the count. It is cached and refreshed by a background poller, so the test
# waits for it instead of sleeping.
GET http://{{host}}/widgets/count
[Options]
retry: 20
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$.count" == 2
