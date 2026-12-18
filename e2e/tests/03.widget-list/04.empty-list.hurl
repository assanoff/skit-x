# =============================================================================
# list · no widgets: an empty list, not an error
#
# docs/swagger.yaml, GET /widgets: the list is an array. With no widgets it is
# an empty one, with zero totals; the count is zero too.
# =============================================================================

GET http://{{host}}/widgets
HTTP 200
[Asserts]
jsonpath "$.data.items" isCollection
jsonpath "$.data.items" count == 0
jsonpath "$.data.pagination.total_items" == 0

GET http://{{host}}/widgets/count
[Options]
retry: 20
retry-interval: 200ms
HTTP 200
[Asserts]
jsonpath "$.count" == 0
