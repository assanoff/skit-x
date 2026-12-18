# =============================================================================
# import · an invalid batch is refused and nothing is queued
#
# docs/swagger.yaml, POST /widgets/import: 400 "invalid argument";
# ImportWidgetsReq requires widgets, minItems 1; every item is a
# CreateWidgetReq (name required, name <= 100, description <= 500).
# A refused batch writes nothing: no widget, no queue task.
# =============================================================================

# widgets missing.
POST http://{{host}}/widgets/import
Content-Type: application/json
{}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "widgets"

# widgets empty: below the minimum of one.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": []}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "widgets"

# One bad item spoils the whole batch: a missing name, and the error says which
# item.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": [{"name": "good"}, {"description": "no name"}]}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "widgets[1].name"

# A name of 101 characters.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": [{"name": "яяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяя"}]}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "widgets[0].name"

# A description of 501 characters.
POST http://{{host}}/widgets/import
Content-Type: application/json
{"widgets": [{"name": "fine", "description": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"}]}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "widgets[0].description"

# Not JSON.
POST http://{{host}}/widgets/import
Content-Type: application/json
`this is not json`
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# Give the worker a few rounds to prove it has nothing to do.
GET http://{{stend_host}}/api/sleep?pause=1
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT (SELECT count(*) FROM widgets) AS widgets,
       (SELECT count(*) FROM queue_tasks) AS queued
```
HTTP 200
[Asserts]
jsonpath "$[0].widgets" == 0
jsonpath "$[0].queued" == 0
