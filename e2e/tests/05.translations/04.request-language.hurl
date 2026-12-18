# =============================================================================
# translations · the request language picks the saved translation
#
# Source: the config help of skit-x (TRANSLATION_DEFAULT_LANG=ru,
# TRANSLATION_SUPPORTED=ru,kk): "the translationrest middleware translates
# responses into the request language (X-Language / Accept-Language) when a
# translation exists". The headers are not in docs/swagger.yaml (a question).
# The list of the headers in the help puts X-Language first: when both are
# sent, X-Language wins (a question to the spec).
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "Original", "description": "The original description"}
HTTP 201
[Captures]
id: jsonpath "$.id"

POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "kk", "name": "Түпнұсқа", "description": "Түпнұсқа сипаттамасы"}
HTTP 200

# No language: the widget as stored.
GET http://{{host}}/widgets/{{id}}
HTTP 200
[Asserts]
jsonpath "$.name" == "Original"
jsonpath "$.description" == "The original description"

GET http://{{host}}/widgets/{{id}}
X-Language: kk
HTTP 200
[Asserts]
jsonpath "$.id" == "{{id}}"
jsonpath "$.name" == "Түпнұсқа"
jsonpath "$.description" == "Түпнұсқа сипаттамасы"

GET http://{{host}}/widgets/{{id}}
Accept-Language: kk
HTTP 200
[Asserts]
jsonpath "$.name" == "Түпнұсқа"
jsonpath "$.description" == "Түпнұсқа сипаттамасы"

# A browser style header: a region and a list with weights.
GET http://{{host}}/widgets/{{id}}
Accept-Language: kk-KZ,kk;q=0.9,en;q=0.8
HTTP 200
[Asserts]
jsonpath "$.name" == "Түпнұсқа"

# Both headers: the explicit X-Language wins.
GET http://{{host}}/widgets/{{id}}
X-Language: kk
Accept-Language: ru
HTTP 200
[Asserts]
jsonpath "$.name" == "Түпнұсқа"

# The list is translated too.
GET http://{{host}}/widgets
X-Language: kk
HTTP 200
[Asserts]
jsonpath "$.data.items[0].id" == "{{id}}"
jsonpath "$.data.items[0].name" == "Түпнұсқа"

# Reading never rewrites the widget.
QUERY http://{{stend_host}}/api/querier
```
SELECT name, description FROM widgets WHERE id = '{{id}}'
```
HTTP 200
[Asserts]
jsonpath "$[0].name" == "Original"
jsonpath "$[0].description" == "The original description"
