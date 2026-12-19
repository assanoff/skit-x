// Package tests holds integration tests that exercise the full HTTP stack
// against a real Postgres started via testcontainers. Run with:
//
//	go test ./internal/tests/...
//
// They are skipped under `go test -short`.
package tests

import (
	"bytes"
	"context"
	"encoding/json/v2"
	"io"
	"log/slog"
	"net/http"
	"net/http/httptest"
	"testing"
	"time"

	"github.com/assanoff/skit/closer"
	"github.com/assanoff/skit/dbtest"

	"github.com/assanoff/skit-x/internal/app/config"
	"github.com/assanoff/skit-x/internal/app/server"
	"github.com/assanoff/skit-x/internal/migrations"
)

func TestWidgetCRUD(t *testing.T) {
	if testing.Short() {
		t.Skip("integration test requires docker")
	}

	ctx := context.Background()
	srv, _ := newTestServer(ctx, t)

	// Create.
	created := mustDo(t, srv, http.MethodPost, "/widgets", `{"name":"gadget","description":"shiny"}`, http.StatusCreated)
	id, _ := created["id"].(string)
	if id == "" {
		t.Fatalf("expected an id, got %v", created)
	}
	if created["name"] != "gadget" {
		t.Fatalf("name mismatch: %v", created)
	}

	// Get by id.
	got := mustDo(t, srv, http.MethodGet, "/widgets/"+id, "", http.StatusOK)
	if got["description"] != "shiny" {
		t.Fatalf("description mismatch: %v", got)
	}

	// List.
	listResp := doReq(t, srv, http.MethodGet, "/widgets", "")
	assertStatus(t, listResp, http.StatusOK)
	var list struct {
		Data struct {
			Items      []map[string]any `json:"items"`
			Pagination struct {
				TotalItems int `json:"total_items"`
			} `json:"pagination"`
		} `json:"data"`
	}
	decode(t, listResp, &list)
	if len(list.Data.Items) != 1 {
		t.Fatalf("expected 1 widget, got %d", len(list.Data.Items))
	}
	if list.Data.Pagination.TotalItems != 1 {
		t.Fatalf("expected total 1, got %d", list.Data.Pagination.TotalItems)
	}

	// Update.
	updated := mustDo(t, srv, http.MethodPut, "/widgets/"+id, `{"description":"updated"}`, http.StatusOK)
	if updated["description"] != "updated" {
		t.Fatalf("update did not apply: %v", updated)
	}
	if updated["name"] != "gadget" {
		t.Fatalf("update should preserve name: %v", updated)
	}

	// Validation error: empty name -> 400 with code.
	bad := doReq(t, srv, http.MethodPost, "/widgets", `{"description":"x"}`)
	assertStatus(t, bad, http.StatusBadRequest)
	var errBody map[string]any
	decode(t, bad, &errBody)
	if errBody["code"] != "invalid_argument" {
		t.Fatalf("expected invalid_argument, got %v", errBody)
	}

	// Delete -> 204, then 404 on read and on a second delete.
	delResp := doReq(t, srv, http.MethodDelete, "/widgets/"+id, "")
	assertStatus(t, delResp, http.StatusNoContent)

	missing := doReq(t, srv, http.MethodGet, "/widgets/"+id, "")
	assertStatus(t, missing, http.StatusNotFound)

	again := doReq(t, srv, http.MethodDelete, "/widgets/"+id, "")
	assertStatus(t, again, http.StatusNotFound)

	// Health endpoints.
	assertStatus(t, doReq(t, srv, http.MethodGet, "/healthz", ""), http.StatusOK)
	assertStatus(t, doReq(t, srv, http.MethodGet, "/readyz", ""), http.StatusOK)
}

// newTestServer starts Postgres, runs migrations, and returns an httptest server
// driving the real application handler.
func newTestServer(ctx context.Context, t *testing.T) (*httptest.Server, config.ServerOpts) {
	t.Helper()
	cfg := startPostgres(ctx, t)

	log := slog.New(slog.DiscardHandler)
	slog.SetDefault(log) // quiet dim/closer init logs

	handler, err := server.Handler(ctx, testCloser(t), cfg, log)
	if err != nil {
		t.Fatalf("build handler: %v", err)
	}
	return startServer(t, handler), cfg
}

// testCloser returns the closer of the service a test builds. It releases what
// the service built (the DB pool, the telemetry) when the test ends, before the
// containers the test started earlier go.
func testCloser(t *testing.T) *closer.Closer {
	t.Helper()
	c := closer.New()
	t.Cleanup(func() { _ = c.CloseSync() })
	return c
}

// startServer serves handler on the in-memory network of httptest, closed at
// the end of the test; requests reach it only through srv.Client(). Client is
// called here because its first call sets srv.URL, which the request helpers
// read before they ask for the client.
func startServer(t *testing.T, handler http.Handler) *httptest.Server {
	t.Helper()
	srv := httptest.NewTestServer(t, handler)
	srv.Client()
	return srv
}

// startPostgres launches a Postgres container, runs migrations via the SDK's
// dbtest helper, and returns an app config pointing at it. Shared by the REST
// and gRPC integration tests. The app's migrations cover only its own domain
// tables; the SDK-owned tables (queue/auditlog/translation) are
// provisioned via EnsureSchema (see ensureSDKSchemas), exactly as the app does
// at startup.
func startPostgres(ctx context.Context, t *testing.T) config.ServerOpts {
	t.Helper()

	pg := dbtest.NewPostgres(ctx, t, dbtest.Config{Migrations: migrations.FS})

	t.Setenv("OTEL_TRACES_EXPORTER", "none") // trace ids without a collector
	cfg := config.ServerOpts{Service: "test"}
	cfg.DB = config.DB{
		User:         pg.Config.User,
		Password:     pg.Config.Password,
		Host:         pg.Config.Host,
		Name:         pg.Config.Name,
		Schema:       pg.Config.Schema,
		MaxIdleConns: pg.Config.MaxIdleConns,
		MaxOpenConns: pg.Config.MaxOpenConns,
		TLS:          !pg.Config.DisableTLS,
	}
	cfg.HTTP.RequestTimeout = 10 * time.Second
	cfg.Translation = config.Translation{DefaultLang: "ru", Supported: "ru,kk"}
	cfg.Dedup.URI = "mem://"

	ensureSDKSchemas(ctx, t, cfg)
	return cfg
}

// --- HTTP helpers ---

func doReq(t *testing.T, srv *httptest.Server, method, path, body string) *http.Response {
	t.Helper()
	var rdr io.Reader
	if body != "" {
		rdr = bytes.NewBufferString(body)
	}
	req, err := http.NewRequest(method, srv.URL+path, rdr)
	if err != nil {
		t.Fatal(err)
	}
	if body != "" {
		req.Header.Set("Content-Type", "application/json")
	}
	resp, err := srv.Client().Do(req)
	if err != nil {
		t.Fatalf("%s %s: %v", method, path, err)
	}
	return resp
}

func mustDo(t *testing.T, srv *httptest.Server, method, path, body string, wantStatus int) map[string]any {
	t.Helper()
	resp := doReq(t, srv, method, path, body)
	assertStatus(t, resp, wantStatus)
	var out map[string]any
	decode(t, resp, &out)
	return out
}

func assertStatus(t *testing.T, resp *http.Response, want int) {
	t.Helper()
	if resp.StatusCode != want {
		b, _ := io.ReadAll(resp.Body)
		_ = resp.Body.Close()
		t.Fatalf("status: got %d want %d (body: %s)", resp.StatusCode, want, b)
	}
}

func decode(t *testing.T, resp *http.Response, v any) {
	t.Helper()
	defer func() { _ = resp.Body.Close() }()
	if err := json.UnmarshalRead(resp.Body, v); err != nil {
		t.Fatalf("decode response: %v", err)
	}
}
