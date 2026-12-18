# =============================================================================
# translations · a saved translation is in the translations table
#
# docs/swagger.yaml, POST /widgets/{id}/translations "Save a widget
# translation": language, name (required), description. The service answers with
# the translated widget. The table translations is the SDK's (found with the
# querier in information_schema: model_name, column_name, key_id, language_id,
# translation_value). The widget itself is not rewritten.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "Original", "description": "The original description"}
HTTP 201
[Captures]
id: jsonpath "$.id"

POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru", "name": "Оригинал", "description": "Исходное описание"}
HTTP 200
[Asserts]
header "Content-Type" contains "application/json"
jsonpath "$.id" == "{{id}}"
jsonpath "$.name" == "Оригинал"
jsonpath "$.description" == "Исходное описание"

# Two rows: one per translated field, for this widget and this language.
QUERY http://{{stend_host}}/api/querier
Content-Type: application/json
{
  "operation": "select",
  "table": "translations",
  "columns": ["model_name", "column_name", "language_id", "translation_value"],
  "where": [{"column": "key_id", "op": "eq", "value": "{{id}}"}],
  "order_by": [{"column": "column_name"}]
}
HTTP 200
[Asserts]
jsonpath "$" count == 2
jsonpath "$[0].model_name" == "widget"
jsonpath "$[0].column_name" == "description"
jsonpath "$[0].language_id" == "ru"
jsonpath "$[0].translation_value" == "Исходное описание"
jsonpath "$[1].column_name" == "name"
jsonpath "$[1].language_id" == "ru"
jsonpath "$[1].translation_value" == "Оригинал"

# The widget itself is as it was created.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "Original"
jsonpath "$.description" == "The original description"

QUERY http://{{stend_host}}/api/querier
```
SELECT name, description FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].name" == "Original"
jsonpath "$[0].description" == "The original description"
