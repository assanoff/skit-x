# =============================================================================
# translations · an invalid translation is refused and stores nothing
#
# docs/swagger.yaml, POST /widgets/{id}/translations: 400 "invalid argument";
# TranslateWidgetReq requires language (maxLength 10) and name (maxLength 100);
# description maxLength 500. A language longer than 10 characters is refused by
# length; a short one that the service does not know is refused as well.
# =============================================================================

POST http://{{host}}/widgets
Content-Type: application/json
{"name": "Chair"}
HTTP 201
[Captures]
id: jsonpath "$.id"

# The language is missing.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"name": "Стул"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"
jsonpath "$.fields[0].field" == "language"

# The name is missing.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru"}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "name"

# A language of 11 characters.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru-Cyrl-KZZ", "name": "Стул"}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "language"

# A name of 101 characters.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru", "name": "яяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяяя"}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "name"

# A description of 501 characters.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "ru", "name": "Стул", "description": "xxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxxx"}
HTTP 400
[Asserts]
jsonpath "$.fields[0].field" == "description"

# Not JSON, and a malformed widget id.
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
`not json`
HTTP 400

POST http://{{host}}/widgets/not-a-uuid/translations
Content-Type: application/json
{"language": "ru", "name": "Стул"}
HTTP 400

# A language the service does not know (the document does not list the
# supported ones: a question to the spec; "xx" is no language in any list).
POST http://{{host}}/widgets/{{id}}/translations
Content-Type: application/json
{"language": "xx", "name": "Стул"}
HTTP 400
[Asserts]
jsonpath "$.code" == "invalid_argument"

# Nothing was stored.
QUERY http://{{stend_host}}/api/querier
```
SELECT count(*) AS n FROM translations
```
HTTP 200
[Asserts]
jsonpath "$[0].n" == 0
