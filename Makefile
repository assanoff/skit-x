.DEFAULT_GOAL := help

APP         := skit-x
GO          ?= go
BIN         := bin/$(APP)

# Version is stamped into the binary (skit/buildinfo.version) and used by `release`.
# Derived from git: the latest tag, or a short SHA (with -dirty) when untagged.
VERSION     ?= $(shell git describe --tags --always --dirty 2>/dev/null || echo dev)
LDFLAGS     := -X github.com/assanoff/skit/buildinfo.version=$(VERSION)

# Gate and CI tools are pinned and run via `go run pkg@version`, nothing to
# install. GOLANGCI matches the golangci-lint version in .github/workflows/ci.yml.
GOLANGCI    ?= github.com/golangci/golangci-lint/v2/cmd/golangci-lint@v2.14.0
GOVULNCHECK ?= golang.org/x/vuln/cmd/govulncheck@v1.9.0
DEADCODE    ?= golang.org/x/tools/cmd/deadcode@v0.52.0
GORELEASE   ?= golang.org/x/exp/cmd/gorelease@v0.0.0-20261009195045-ca0d7ba23607
SWAG        ?= github.com/swaggo/swag/v2/cmd/swag@v2.0.0-rc6
OASDIFF     ?= github.com/oasdiff/oasdiff@v1.33.0
# Plain `=`, not `?=`: GNU make 3.81 (macOS) predefines LINT = lint, which `?=`
# does not override. A local binary still works: make lint LINT=golangci-lint.
LINT         = $(GO) run $(GOLANGCI)

# Convenience tools outside any gate; latest is fine.
TPARSE      ?= github.com/mfridman/tparse@latest

# COVERDIR is the gitignored directory all coverage artifacts live in, so they
# never clutter the repo root: the profile/HTML written by `make cover` /
# `cover-integration` / `cover-report`, and the raw GOCOVERDIR counter files the
# instrumented binary flushes (collected from a mounted volume in the external
# e2e repo). COVER=1 switches `make build` to a coverage-instrumented binary
# (go build -cover) for that external run.
COVERDIR     ?= coverdata
COVERPROFILE ?= $(COVERDIR)/coverage.out
COVERHTML    := $(COVERDIR)/coverage.html
# THRESHOLD is the `cover-check` CI gate (measured over the integration suite).
THRESHOLD    ?= 65
ifeq ($(COVER),1)
COVERFLAGS := -cover -covermode=atomic -coverpkg=./...
endif

# OpenAPI spec (REST contract) generated from swag annotations.
SPEC        := docs/swagger.json
SWAG_FLAGS  := -g main.go -o docs --v3.1 --ot json,yaml --parseDependency --parseInternal

# ---------------------------------------------------------------------------
# Help
# ---------------------------------------------------------------------------
.PHONY: help
help: ## Show this help
	@grep -hE '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) | \
		awk 'BEGIN {FS = ":.*?## "}; {printf "  \033[36m%-18s\033[0m %s\n", $$1, $$2}'

# ---------------------------------------------------------------------------
# Develop
# ---------------------------------------------------------------------------
.PHONY: check
check: tidy-check fix-check lint lint-rules vuln test ## Everything CI checks

.PHONY: tidy
tidy: ## go mod tidy
	$(GO) mod tidy

.PHONY: tidy-check
tidy-check: ## go.mod and go.sum are tidy, the module cache is untampered
	$(GO) mod tidy -diff
	$(GO) mod verify

.PHONY: fmt
fmt: ## Format with the .golangci.yml formatters (gofumpt, goimports)
	$(LINT) fmt

.PHONY: vet
vet: ## go vet
	$(GO) vet ./...

.PHONY: lint
lint: ## Run golangci-lint
	$(LINT) run

.PHONY: lint-rules
lint-rules: ## Project rules: no else, one-line functions fit in 80 columns
	@bash scripts/lint-rules.sh

# `run --fix` exits non-zero while findings without an autofix remain; the
# leading `-` lets formatting still run. Review the diff: an autofix can be
# wrong (errorlint on a recover() value, fatcontext shadowing a variable).
.PHONY: fix
fix: ## Apply go fix, linter autofixes and formatting
	$(GO) fix ./...
	-$(LINT) run --fix
	$(LINT) fmt

.PHONY: fix-check
fix-check: ## go fix -diff: modernizations and //go:fix inline are applied
	$(GO) fix -diff ./...

.PHONY: vuln
vuln: ## Known vulnerabilities in reachable code
	$(GO) run $(GOVULNCHECK) ./...

# A report, not a gate: test-only helpers (WithDialect, server.Handler) and
# accessors kept as examples (reqctx.TenantID) count as dead from main.
.PHONY: deadcode
deadcode: ## Report functions main never reaches
	$(GO) run $(DEADCODE) ./...

.PHONY: build
build: ## Build the versioned binary into bin/ (COVER=1 for a coverage-instrumented build)
	$(GO) build $(COVERFLAGS) -ldflags "$(LDFLAGS)" -o $(BIN) .
	@echo "built $(BIN) ($(VERSION))$(if $(COVERFLAGS), [coverage-instrumented],)"

.PHONY: build-cover
build-cover: ## Cross-compile a static linux coverage-instrumented binary (for the external e2e image; override GOOS/GOARCH)
	CGO_ENABLED=0 GOOS=$(or $(GOOS),linux) GOARCH=$(or $(GOARCH),amd64) \
		$(GO) build -cover -covermode=atomic -coverpkg=./... -trimpath -ldflags "$(LDFLAGS)" -o $(BIN) .
	@echo "built instrumented $(BIN) for $(or $(GOOS),linux)/$(or $(GOARCH),amd64)"

.PHONY: run
run: ## Run the server (go run . serve). Ctrl+C shuts down gracefully (not a make error).
	@trap 'exit 0' INT; $(GO) run -ldflags "$(LDFLAGS)" . serve

# These commands run the same binary with a subset of the options, the way the
# split deployment does (see internal/app/server/options.go). Ports are shifted
# so all three can run side by side against one database.
.PHONY: run-http
run-http: ## Run the transports only on :8080, debug on :6060
	@trap 'exit 0' INT; $(GO) run -ldflags "$(LDFLAGS)" . http

.PHONY: run-worker
run-worker: ## Run the background workers only, debug on :6061
	@trap 'exit 0' INT; DEBUG_ADDR=localhost:6061 $(GO) run -ldflags "$(LDFLAGS)" . worker

.PHONY: run-consumer
run-consumer: ## Run the queue consumers only, debug on :6062
	@trap 'exit 0' INT; DEBUG_ADDR=localhost:6062 BROKER_HOST=localhost $(GO) run -ldflags "$(LDFLAGS)" . consumer

# ---------------------------------------------------------------------------
# Test
# ---------------------------------------------------------------------------
.PHONY: test
test: ## Run unit tests (short, race, random order) with per-package coverage
	$(GO) test -race -short -shuffle=on -cover ./...

.PHONY: test-json
test-json: ## Unit tests with a pretty pass/fail + coverage summary (tparse)
	@bash -o pipefail -c '$(GO) test -short -race -shuffle=on -cover ./... -json | $(GO) run $(TPARSE) -all'

.PHONY: cover
cover: ## Write a unit-test coverage profile, print the total, and render the HTML
	@mkdir -p $(COVERDIR)
	$(GO) test -short -covermode=atomic -coverprofile=$(COVERPROFILE) ./...
	@$(GO) tool cover -func=$(COVERPROFILE) | tail -n1
	@$(GO) tool cover -html=$(COVERPROFILE) -o $(COVERHTML) && echo ">> wrote $(COVERHTML)"

.PHONY: test-integration
test-integration: ## Run integration tests (requires docker)
	$(GO) test -race -count=1 ./internal/tests/...

.PHONY: cover-integration
cover-integration: ## Integration coverage (docker): credits coverage to every package the tests exercise
	@mkdir -p $(COVERDIR)
	$(GO) test -count=1 -coverpkg=./... -covermode=atomic -coverprofile=$(COVERPROFILE) ./internal/tests/...
	@$(GO) tool cover -func=$(COVERPROFILE) | tail -n1
	@$(GO) tool cover -html=$(COVERPROFILE) -o $(COVERHTML) && echo ">> wrote $(COVERHTML)"

.PHONY: cover-check
cover-check: ## Fail if integration coverage is below THRESHOLD% (CI gate; docker; override THRESHOLD=NN)
	@mkdir -p $(COVERDIR)
	$(GO) test -count=1 -coverpkg=./... -covermode=atomic -coverprofile=$(COVERPROFILE) ./internal/tests/...
	@total=$$($(GO) tool cover -func=$(COVERPROFILE) | awk '/^total:/ {print $$3}' | tr -d '%'); \
	if awk "BEGIN { exit !($$total + 0 >= $(THRESHOLD)) }"; then \
		echo ">> coverage $$total% >= $(THRESHOLD)% — OK"; \
	else \
		echo ">> coverage $$total% < $(THRESHOLD)% — FAIL"; exit 1; \
	fi

# cover-report turns a directory of raw coverage counter files into a report.
# The counters come from a coverage-instrumented binary (built with COVER=1 /
# `make build-cover`) run as a REAL process — typically in the EXTERNAL e2e repo
# (hurl scenarios + docker assembly), with GOCOVERDIR set to a mounted volume the
# container flushes on graceful SIGTERM. Copy/mount that volume here as $(COVERDIR)
# and run this. It must run in THIS repo because go tool cover maps counters back
# to the module source. This credits main/cmd flag parsing, server bootstrap, the
# worker supervisor and graceful-shutdown paths — code `go test` never executes.
# To fold in the in-process unit+integration counters too, emit them into the same
# dir first: go test -coverpkg=./... ./... -args -test.gocoverdir=$(COVERDIR)
.PHONY: cover-tests
cover-tests: ## Emit in-process unit+integration coverage counters into COVERDIR (atomic; needs docker) — for merging with the e2e binary counters
	@test -n "$(COVERDIR)" || { echo "usage: make cover-tests COVERDIR=path"; exit 1; }
	@mkdir -p "$(COVERDIR)"
	$(GO) test -coverpkg=./... -covermode=atomic ./... -args -test.gocoverdir="$(COVERDIR)"

.PHONY: cover-report
cover-report: ## Report from collected GOCOVERDIR counters (COVERDIR=path, from the e2e run)
	@test -n "$$(ls -A $(COVERDIR) 2>/dev/null)" || { \
		echo "no counter files in $(COVERDIR)/ — point COVERDIR at the GOCOVERDIR collected from the e2e run"; exit 1; }
	$(GO) tool covdata textfmt -i $(COVERDIR) -o $(COVERPROFILE)
	@$(GO) tool cover -func=$(COVERPROFILE) | tail -n1
	@$(GO) tool cover -html=$(COVERPROFILE) -o $(COVERHTML) && echo ">> wrote $(COVERHTML)"

# ---------------------------------------------------------------------------
# Local infrastructure (Postgres for `make run` / `make migrate`)
# ---------------------------------------------------------------------------
.PHONY: up
up: ## Start local dependencies (docker compose up -d)
	docker compose up -d

.PHONY: down
down: ## Stop local dependencies (docker compose down)
	docker compose down

.PHONY: up-observability
up-observability: ## Start the dependencies and the observability stand: Jaeger :16686, Prometheus :9091, Grafana :3000
	docker compose --profile observability up -d

.PHONY: down-observability
down-observability: ## Stop the dependencies and the observability stand
	docker compose --profile observability down

# ---------------------------------------------------------------------------
# Database migrations (reads config from .env, like the app)
# ---------------------------------------------------------------------------
.PHONY: migrate
migrate: ## Apply all migrations (up)
	$(GO) run . migrate up

.PHONY: migrate-down
migrate-down: ## Roll back one migration
	$(GO) run . migrate down

.PHONY: migrate-status
migrate-status: ## Show migration status
	$(GO) run . migrate status

# ---------------------------------------------------------------------------
# Protobuf / gRPC codegen
# ---------------------------------------------------------------------------
# Baseline the wire contract is diffed against. Defaults to the latest release
# tag; falls back to the `main` branch when there is no tag yet. Override, e.g.
#   make breaking AGAINST='.git#branch=main,subdir=proto'
BUF_BASELINE ?= $(shell git describe --tags --abbrev=0 2>/dev/null || echo main)
AGAINST      ?= .git#subdir=proto,ref=$(BUF_BASELINE)

.PHONY: proto
proto: ## Generate gRPC code from .proto (run proto-tools first)
	buf lint proto && buf generate proto

.PHONY: breaking
breaking: ## Detect breaking changes in the gRPC/proto contract vs $(BUF_BASELINE)
	buf breaking proto --against '$(AGAINST)'

.PHONY: openapi
openapi: ## Generate the OpenAPI 3.1 REST spec from swag annotations -> docs/
	$(GO) run $(SWAG) init $(SWAG_FLAGS)

.PHONY: breaking-rest
breaking-rest: openapi ## Detect breaking REST changes (oasdiff) vs the spec at the latest tag
	@cur=$$(git tag --list 'v*' | sort -V | tail -1); \
	if [ -z "$$cur" ]; then echo ">> no tag yet — REST baseline unavailable, skipping"; exit 0; fi; \
	base=$$(mktemp); \
	if ! git show $$cur:$(SPEC) > $$base 2>/dev/null; then echo ">> no $(SPEC) at $$cur, skipping"; exit 0; fi; \
	$(GO) run $(OASDIFF) breaking --fail-on ERR $$base $(SPEC)

.PHONY: proto-tools
proto-tools: ## Install protobuf codegen tools (buf, protoc-gen-go, protoc-gen-go-grpc)
	$(GO) install github.com/bufbuild/buf/cmd/buf@latest
	$(GO) install google.golang.org/protobuf/cmd/protoc-gen-go@latest
	$(GO) install google.golang.org/grpc/cmd/protoc-gen-go-grpc@latest

.PHONY: tools
tools: proto-tools ## Install convenience dev tools (test output, proto)
	$(GO) install $(TPARSE)
	@echo "installed: tparse (+ proto tools)"

# ---------------------------------------------------------------------------
# Release & contract tracking
#
# The contract this service exposes to others is threefold, each with its own
# diff gate vs the latest tag:
#   - Go API  : gorelease — only api/, core/, gen/ are public (the rest is under
#               internal/), so the module-wide diff is scoped to the contract.
#   - gRPC    : buf breaking            (make breaking)
#   - REST    : oasdiff on the OpenAPI  (make breaking-rest)
#
# release-suggest aggregates all three; release-auto tags gorelease's suggestion
# but refuses when a wire gate (gRPC/REST) reports a breaking change: that bump is
# a deliberate one, a minor on v0.x and a major from v1 on. check-version enforces
# one semver step.
# ---------------------------------------------------------------------------
.PHONY: gorelease
gorelease: ## Go-API diff of the public packages (api/, core/, gen/) vs the latest tag
	$(GO) run $(GORELEASE)

.PHONY: release-suggest
release-suggest: openapi ## Suggest the next version from the Go + gRPC + REST contract diffs
	@echo "── Go API (gorelease) ──";   $(GO) run $(GORELEASE) || true
	@echo "── gRPC (buf breaking) ──";  $(MAKE) -s breaking      && echo "  gRPC: compatible" || echo "  gRPC: BREAKING"
	@echo "── REST (oasdiff) ──";       $(MAKE) -s breaking-rest && echo "  REST: compatible" || echo "  REST: BREAKING"
	@echo "Pick gorelease's suggestion; if any wire gate is BREAKING: a minor on v0.x, a major from v1 on."

.PHONY: release-auto
release-auto: check-clean openapi ## Tag & push gorelease's suggested version (refuses on a wire-contract break)
	@$(MAKE) -s breaking      || { echo "gRPC contract broke — bump a minor on v0.x, a major from v1 on: make release V=..."; exit 1; }
	@$(MAKE) -s breaking-rest || { echo "REST contract broke — bump a minor on v0.x, a major from v1 on: make release V=..."; exit 1; }
	@v=$$($(GO) run $(GORELEASE) 2>/dev/null | sed -n 's/^Suggested version: //p'); \
	if [ -z "$$v" ]; then \
		echo "gorelease gave no suggestion (incompatible Go API or first release) — use make release V=..."; exit 1; \
	fi; \
	echo ">> gorelease suggests $$v"; $(MAKE) release V=$$v

.PHONY: check-clean
check-clean:
	@test -z "$$(git status --porcelain)" || \
		{ echo "working tree is dirty — commit (or stash) changes before releasing"; \
		  git status --short; exit 1; }

.PHONY: check-version
check-version:
	@test -n "$(V)" || { echo "usage: make release V=vX.Y.Z"; exit 1; }
	@echo "$(V)" | grep -qE '^v[0-9]+\.[0-9]+\.[0-9]+$$' || \
		{ echo "V must be vX.Y.Z (no prerelease/build suffix): got $(V)"; exit 1; }
	@cur=$$(git tag --list 'v*' | grep -E '^v[0-9]+\.[0-9]+\.[0-9]+$$' | sort -V | tail -n1); \
	if [ -z "$$cur" ]; then \
		echo ">> first release ($(V)); no prior tag to compare against"; \
	else \
		cv=$${cur#v}; cM=$${cv%%.*}; cr=$${cv#*.}; cm=$${cr%%.*}; cp=$${cr##*.}; \
		np="v$$cM.$$cm.$$((cp + 1))"; nm="v$$cM.$$((cm + 1)).0"; nj="v$$((cM + 1)).0.0"; \
		case "$(V)" in \
			"$$np"|"$$nm"|"$$nj") echo ">> $(V) is exactly one step above $$cur" ;; \
			*) echo "ERROR: $(V) must be exactly one step above the latest tag $$cur"; \
			   echo "       allowed: $$np (patch) | $$nm (minor) | $$nj (major)"; exit 1 ;; \
		esac; \
	fi

.PHONY: release
release: check-clean check-version ## Tag & push a release: make release V=v0.1.0
	@echo ">> verifying build & tests"; $(GO) build ./... && $(GO) test -short ./...
	@echo ">> tagging $(V)"; git tag -a $(V) -m "Release $(V)"
	@echo ">> pushing $(V)"; git push origin $(V)
