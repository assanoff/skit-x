# e2e of skit-x: the example project of stend

Black-box tests of skit-x, a widget service (REST, gRPC, PostgreSQL, a background import queue, an outbound
webhook), run in a stand of [stend](https://github.com/assanoff/stend). They show its **mock server** as the
receiver of the `widget.created` webhook and its **querier** as the way to seed and check the database. The tests
are written from `docs/swagger.yaml`, the proto, the migrations and the config help of skit-x, not from its code.

```
stend up                  # build skit-x here, start the stand, print its addresses
stend suite --report      # run every suite inside the stand, then the coverage report
stend run 06.webhook      # one suite (or one file) on the running stand
stend ps                  # the stand and its addresses; stend open opens its UI
stend logs app -f         # the log of skit-x; stend exec app -- sh for a shell
stend down -v             # remove the stand, its volumes and its state
```

The stand is described by `.stend/` of the repository: `stend.yaml` (the manifest), `compose.yml` (skit-x and
toxiproxy on top of `docker-compose.yml`), `Dockerfile` and `toxiproxy.json`. `stend check` tells what is missing,
`stend config` shows every value with the file it comes from. Needs Go, Docker with compose 2.24 or later, and
`../skit` next to this repository (`go.mod` replaces `github.com/assanoff/skit` with it, so skit-x is built on this
machine, not in the image).

**The image of stend.** The tests run in the sidecar of the stand, an image of stend. A release of stend takes its
own image. A stend built from a checkout has none: build one from that checkout and name it with `STEND_IMAGE`,
for example with the checkout in `../stend` (`Dockerfile.local` copies `build/stend` of its context; set `GOARCH`
when the Docker server has another architecture than this machine):

```
ctx=$(mktemp -d) && mkdir "$ctx/build"
(cd ../stend && GOOS=linux CGO_ENABLED=0 go build -o "$ctx/build/stend" ./cmd/stend)
docker build -f ../stend/Dockerfile.local -t stend-dev:local "$ctx"
STEND_IMAGE=stend-dev:local stend up
```

or set `stend.image` in `.stend/local.yaml`, which is of this checkout only.

The manifest needs a stend with the gRPC bridge, newer than v0.7.3: an older one stops at the key `stend.grpc`.

## The stand

| Service | What it is | Inside the stand |
|---|---|---|
| app | skit-x built with coverage; `migrate up`, then `serve` | REST `app:8080` (`{{host}}`), gateway `app:8081` (`{{gateway_host}}`), gRPC `app:9090`, technical server `app:6060` with `/healthz`, `/readyz`, `/metrics` (`{{debug_host}}`) |
| postgres | the database of `docker-compose.yml` | `postgres:5432`, database `skit` |
| stend | the sidecar: querier, mock server, gRPC bridge, docker logs; runs hurl | API `localhost:8081` from inside it (`{{stend_host}}`), mock engine `stend:8080` |
| toxiproxy | between app and the webhook receiver (proxy `webhook`, `:8091`) and its database (proxy `postgres`, `:5433`) | API `toxiproxy:8474` (`{{toxiproxy_host}}`) |

hurl runs inside the sidecar, so the variables of the tests are addresses inside the stand: `vars` of
`.stend/stend.yaml`, the same for runs started in the UI. On this machine every port is published on an ephemeral
port of 127.0.0.1: `stend ps` lists them. The application gets new ones whenever it restarts, also after the
coverage step of `stend suite`. The broker and Redis of `docker-compose.yml` are off in this stand, and so is auth.

The settings of skit-x are in `.stend/compose.yml`: the webhook goes to `http://toxiproxy:8091/hooks/widget-created`
with 4 attempts, a 1 s timeout per attempt, a first retry delay of 200 ms and a cap of 1 s; the import worker polls
every 200 ms and the widget count refreshes every second; the database is reached through toxiproxy. The querier
and the resets of `suite.conf` go to the database directly.

## Tests

`tests/NN.group/<name>.hurl` is the technique; `<name>.json` beside it tells the same in domain words (context,
steps, proof, source: the spec sentence or "QA practice"). `suite.conf` of a group says which tables to truncate
before the group and between its files.

| Group | What it covers |
|---|---|
| `00.smoke` | liveness and readiness probes |
| `01.widget-crud` | create, read, update, delete; field limits (characters, not bytes), unknown ids, unique names |
| `02.widgets-in-database` | the querier: the API writes what is in the table, the API reads what is seeded in it, refused requests leave it unchanged |
| `03.widget-list` | order, paging, totals, count, the gRPC gateway paging, keyset (cursor) paging |
| `04.import` | the async import ends with the widgets in the table; invalid batches queue nothing |
| `05.translations` | translations are stored per field and language; the request language (`X-Language`, `Accept-Language`) picks them |
| `06.webhook` | the receiver: delivery, one per widget, retries of 429/503, Retry-After, timeout, unreachable receiver, errors logged |
| `07.admin-settings` | the settings of the administrator: import limit and read-only mode (each file restores the defaults) |
| `08.gateway` | the gRPC HTTP gateway: get, update, delete, its errors and the validation of updates |
| `09.database-outage` | the database taken away with toxiproxy: probes, refused work, recovery |
| `10.users-products` | the other two models: users (unique email) and products, with the querier; `Idempotency-Key` on products |
| `11.auditlog` | the audit trail of a widget: versions, diff, changes, compaction |
| `12.grpc` | the gRPC API: create, read, list, partial update, delete; an invalid name with its details; a deadline |

`12.grpc` calls gRPC through the bridge of stend: `POST /api/grpc/<service>/<method>` with the request as JSON, over
server reflection. `grpcurl -plaintext 127.0.0.1:<port> list`, with the port that `stend ps` shows for 9090, does the
same by hand.

### Red on purpose

Nine tests are red: each is a defect of skit-x that is not fixed yet, and the test stays as the regression test of
its fix. A run counts only red tests outside this list. The last run: 63 files, 54 green, these 9 red, and e2e
coverage of skit-x 69.6 %.

| Defect of skit-x | Red test |
|---|---|
| NUL in a widget name is a 500 with the database error text, not a 400 | `01.widget-crud/06.control-character-in-name` |
| Renaming a widget to a taken name is a 500 naming the constraint, not a 409 | `01.widget-crud/10.update-to-taken-name` |
| An update to an empty name is saved | `01.widget-crud/11.update-to-empty-name` |
| `WEBHOOK_TIMEOUT` bounds the whole delivery: a 503 receiver gets 3 attempts, not 4 | `06.webhook/06.retries-503-up-to-max-attempts` |
| The same bound leaves no room for `Retry-After`: a 429 receiver gets 1 attempt | `06.webhook/07.retries-429-honor-retry-after` |
| The same `Idempotency-Key` with another body replays the first answer with 201 | `10.users-products/05.idempotency-key-other-body` |
| A cursor that decodes but was never issued is a 500, not a 400 | `03.widget-list/08.invalid-cursor` |
| The gateway update takes a 101-character name; empty and taken names as above | `08.gateway/03.update-validation` |
| The audit trail lists `created_at` as changed (nanoseconds against microseconds) | `11.auditlog/02.changes-list-only-real-changes` |

The two webhook defects have one root: the client's timeout covers all retries (`internal/app/deps/eventbus.go`).

### The stub of the webhook receiver (`mocks/mocks.yml`)

The service POSTs `/hooks/widget-created` with `{"id", "name", "description", "created_at"}`. The stub answers
by the **widget name**:

| Name starts with | Answer |
|---|---|
| anything else | 200 `{"received": true}` |
| `hook-503-` | 503 every time |
| `hook-429-` | 429 with `Retry-After: 1` every time |
| `hook-500-` | 500 every time |
| `hook-400-` | 400 every time |
| `hook-slow-` | 200 after 3 s (longer than the 1 s timeout) |

A test can add a mock of its own on top (newer mocks win; `context.times: 1` fires once):
`06.webhook/08.transient-failure-recovers.hurl` models a receiver that fails once.

## Traps

- **State survives between files.** The mock server keeps its session and history: every file that looks at the
  webhook starts with `POST /api/mockserver/api/reset`, then `POST /api/mockserver/mocks/reload` (the file stub
  back). Toxiproxy keeps its proxies: such files also `POST /reset` and leave the proxies enabled. The settings of
  the administrator are in the database and are not reset: each file of `07.admin-settings` puts the defaults back.
- **No remigrate.** The stand has no `reset.remigrate`: skit-x embeds its migrations and only migrates up, so
  `suite.conf` truncates tables (`truncate:widgets`). The SDK creates more tables at startup (`queue_tasks`,
  `translations`, `settings`, `audit_log`); the groups that use them truncate them too.
- **Wait, do not sleep.** The import queue, the cached count and the webhook history are waited for with hurl
  `[Options] retry` / `retry-interval`. A pause (`GET /api/sleep?pause=N`) is only used to show that something did
  *not* happen.
- **A test that takes a dependency away must give it back.** `09.database-outage` switches the proxy `postgres` off in
  the middle; its requests during the outage accept any status and only *capture* it, the proxy is switched on, and then
  everything is asserted. Otherwise a failed assertion would leave the database away for the groups after it.
- **Idempotency keys** live in the memory of the app while it runs: a test draws a fresh key from the database
  (`gen_random_uuid()`), a constant would be answered from an older run.
- **Names are unique** in the widgets table (a unique index): every file uses names of its own.
- **Fixtures** are read by hurl only from the directory of the test: `tests/04.import/fixtures/`.
- The `since` of `/api/docker/logs` has a resolution of a second.
