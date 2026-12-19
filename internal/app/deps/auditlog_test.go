package deps

import (
	"context"
	"log/slog"
	"testing"

	"github.com/matryer/is"

	"github.com/assanoff/skit/auditlog"
	"github.com/assanoff/skit/auditlog/audittest"
	"github.com/assanoff/skit/dbx"
)

// initAuditLog subscribes the audit log to the bus without building it, so
// InitDeps connects to no database.
func TestInitAuditLogConnectsToNothing(t *testing.T) {
	is := is.New(t)
	d := &Deps{
		Logger: slog.New(slog.DiscardHandler),
		DB: func(context.Context) *dbx.DB {
			t.Fatal("initAuditLog resolved the DB")
			return nil
		},
	}
	_, err := initBus(d)
	is.NoErr(err)

	_, err = initAuditLog(d)
	is.NoErr(err)
}

// The first event builds the audit log for every later one, and dim keeps a
// failed build for good: the build must not see the cancel of that event's
// context.
func TestLazyRecorderBuildsWithoutCancel(t *testing.T) {
	is := is.New(t)
	var buildErr error
	rec := lazyRecorder(func(ctx context.Context) *auditlog.Core {
		buildErr = ctx.Err()
		return auditlog.NewCore(nil, audittest.NewStore())
	})
	ctx, cancel := context.WithCancel(context.Background())
	cancel() // the request of the first event is gone

	rec.Record(ctx, auditlog.NewAuditLog{ModelType: "widget", ModelID: "1"})
	is.NoErr(buildErr) // the build saw a live context
}
