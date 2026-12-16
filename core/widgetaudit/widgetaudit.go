// Package widgetaudit is an example broker consumer. It records every
// widget.created event it receives into the widget_event_log table, keyed by
// the CloudEvents id and time so at-least-once redelivery de-duplicates (ON
// CONFLICT DO NOTHING). It demonstrates the consumer side of the
// publish->consume flow.
// The ON CONFLICT is what makes it exactly-once: the effect and its mark commit
// together in one database. The wiring also wraps Handle in dedup
// (internal/app/idempotency) — only to show that wrapper; a consumer whose
// effect leaves the database relies on it.
// The trace of the producer continues through the RabbitMQ consumer of the
// wiring: Handle runs under its consumer span, and its logs carry the trace_id
// of the request that created the widget.
//
// widget_event_log is partitioned by the month of the time of the event;
// Partitions keeps its partitions (the partition package of skit). An event of
// a month without a partition is retried until its partition is made.
package widgetaudit

import (
	"context"
	"errors"
	"fmt"
	"log/slog"
	"time"
	"uuid"

	"github.com/assanoff/skit/broker"
	"github.com/assanoff/skit/dbx"
	"github.com/assanoff/skit/partition"
)

// Recorder persists received events to the audit log.
type Recorder struct {
	log *slog.Logger
	db  *dbx.DB
}

// New builds a Recorder.
func New(log *slog.Logger, db *dbx.DB) *Recorder {
	return &Recorder{log: log, db: db}
}

// Partitions builds the keeper of the monthly partitions of widget_event_log:
// those of the current and the next month, and none older than retention (0
// keeps them all). Its Maintain is the tick of a worker.Loop.
func Partitions(log *slog.Logger, db *dbx.DB, retention time.Duration) (*partition.Keeper, error) {
	return partition.New(log, db, partition.Config{
		Tables:    []string{"widget_event_log"},
		Period:    partition.Month,
		Retention: retention,
	})
}

// Handle implements broker.Handler: it writes one audit row per event. A
// malformed id or an event without a time is Permanent — retrying cannot fix
// it; a transient DB error, a month without a partition included, is retried.
// The consumer logs the error and marks its span with it.
func (r *Recorder) Handle(ctx context.Context, m broker.Message) error {
	id, err := uuid.Parse(m.ID)
	if err != nil {
		return broker.Permanent(fmt.Errorf("widgetaudit: event id: %w", err))
	}
	if m.Time.IsZero() {
		return broker.Permanent(errors.New("widgetaudit: event without a time"))
	}

	// received_at defaults to now() in the schema.
	const q = `
		INSERT INTO widget_event_log (event_id, occurred_at, type, payload)
		VALUES (:event_id, :occurred_at, :type, :payload)
		ON CONFLICT (event_id, occurred_at) DO NOTHING`
	arg := struct {
		EventID    dbx.UUID  `db:"event_id"`
		OccurredAt time.Time `db:"occurred_at"`
		Type       string    `db:"type"`
		Payload    []byte    `db:"payload"`
	}{EventID: dbx.UUID(id), OccurredAt: m.Time, Type: m.Type, Payload: m.Data}

	if err := dbx.NamedExec(ctx, r.db, q, arg); err != nil {
		return fmt.Errorf("widgetaudit: record: %w", err)
	}
	r.log.InfoContext(ctx, "widgetaudit: recorded event", "event_id", id, "type", m.Type)
	return nil
}
