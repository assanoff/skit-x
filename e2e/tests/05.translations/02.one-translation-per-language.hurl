# =============================================================================
# translations · saving again replaces, another language adds
#
# QA practice (repeats): a translation is kept per widget, field and language.
# Saving the same language twice leaves the last value, not two rows; a second
# language is a second set of rows.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "Table"}
HTTP 201
[Captures]
id: jsonpath "$.id"

POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru", "name": "Стол"}
HTTP 200

# The same language again, another value.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru", "name": "Столик"}
HTTP 200
[Asserts]
jsonpath "$.name" == "Столик"

QUERY http://{{stend_host}}/api/querier
```
SELECT translation_value FROM translations WHERE key_id = '{{id}}' AND column_name = 'name' AND language_id = 'ru'
```
HTTP 200
[Asserts]
jsonpath "$" count == 1
jsonpath "$[0].translation_value" == "Столик"

# Another language is a row of its own, and the first one is untouched.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "kk", "name": "Үстел"}
HTTP 200

QUERY http://{{stend_host}}/api/querier
```
SELECT language_id, translation_value FROM translations WHERE key_id = '{{id}}' AND column_name = 'name' ORDER BY language_id
```
HTTP 200
[Asserts]
jsonpath "$" count == 2
jsonpath "$[0].language_id" == "kk"
jsonpath "$[0].translation_value" == "Үстел"
jsonpath "$[1].language_id" == "ru"
jsonpath "$[1].translation_value" == "Столик"
