package deps

import (
	"context"
	"fmt"

	"github.com/assanoff/skit/auditlog"
	"github.com/assanoff/skit/auditlog/auditbus"
	"github.com/assanoff/skit/auditlog/auditpg"
	"github.com/assanoff/skit/dim"
)

// initAuditLog declares the audit-log core over its Postgres store and
// subscribes it to audit events on the in-process bus. Recording happens at the domain layer:
// the widget Core publishes an auditbus.Event on each mutation, the consumer wired
// here records a versioned snapshot — so every path (REST, gRPC, workers) is
// audited uniformly, without transport middleware. The read API is exposed
// separately via auditrest.NewHandlers (see app/server).
//
// The core is not built here, so InitDeps connects to no database. The first
// to resolve it builds it: the audit routes of Install when a command serves
// them, else the first audit event (the worker that imports widgets).
var initAuditLog = func(c *Deps) (dim.CleanupFunc, error) {
	c.AuditLog = dim.OnceWithName("AuditLog", func(ctx context.Context) (*auditlog.Core, error) {
		a := c.Opts.Audit
		// The audit_log table is owned by the SDK auditlog package, so the first
		// build provisions it via EnsureSchema (advisory-lock guarded).
		store := auditpg.NewStore(c.Logger, c.DB(ctx))
		if err := store.EnsureSchema(ctx); err != nil {
			return nil, fmt.Errorf("ensure auditlog schema: %w", err)
		}
		// Opportunistic inline compaction: every AutoCompactEvery versions, Create
		// thins that model's history (best-effort) so it stays bounded without a
		// separate sweep. The same options back the POST /auditlog/compact endpoint.
		return auditlog.NewCore(
			c.Logger, store,
			auditlog.WithAutoCompact(a.AutoCompactEvery, auditlog.CompactOptions{
				Factor:      a.Factor,
				KeepRecent:  a.KeepRecent,
				MaxVersions: a.MaxVersions,
			}),
		), nil
	})

	auditbus.Register(c.Bus(context.Background()), lazyRecorder(c.AuditLog))
	return nil, nil
}

// lazyRecorder records through the recorder it resolves on each call; dim
// builds it on the first.
type lazyRecorder dim.Provider[*auditlog.Core]

// Record resolves the recorder and records entry through it. The recorder is
// resolved without the cancel of ctx: dim keeps a failed build for good, so
// the request of the first event must not fail it by going away.
func (r lazyRecorder) Record(ctx context.Context, entry auditlog.NewAuditLog) {
	r(context.WithoutCancel(ctx)).Record(ctx, entry)
}
