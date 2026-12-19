// Package server assembles the application from the options a command lists.
// New builds the Deps container — the initializers register their cleanups
// with the closer the command gives it — and then applies the options (see
// options.go): HTTP servers with their route sets, the gRPC server and its
// gateway, background workers, queue consumers. app.Run then supervises what
// they added and closes that closer after it returns.
package server

import (
	"context"
	"errors"
	"log/slog"
	"net/http"
	"strings"
	"time"

	"github.com/assanoff/skit/app"
	"github.com/assanoff/skit/broker/rabbitmq"
	"github.com/assanoff/skit/closer"
	"github.com/assanoff/skit/grpcgateway"
	"github.com/assanoff/skit/grpcserver"
	"github.com/assanoff/skit/health"
	"github.com/assanoff/skit/httpserver"
	"github.com/assanoff/skit/metrics"
	"github.com/assanoff/skit/middleware"
	"github.com/assanoff/skit/outbox"
	"github.com/assanoff/skit/queue"
	"github.com/assanoff/skit/rest"
	"github.com/assanoff/skit/worker"

	"github.com/assanoff/skit-x/core/widget"
	"github.com/assanoff/skit-x/core/widgetaudit"
	"github.com/assanoff/skit-x/core/widgetimport"
	"github.com/assanoff/skit-x/internal/app/config"
	"github.com/assanoff/skit-x/internal/app/deps"
	"github.com/assanoff/skit-x/internal/app/idempotency"
)

// App is the assembled application: what the process runs, by kind. Every part
// is a worker.Runnable; Runnables hands them all to app.Run.
type App struct {
	opts   config.ServerOpts
	log    *slog.Logger
	d      *deps.Deps
	closer *closer.Closer // releases what the options build, e.g. the gateway

	// mids is the application middleware of the business routes, built by
	// the first Install (see appMids).
	mids []rest.MidFunc

	servers   []listener
	workers   []worker.Runnable
	consumers []worker.Runnable
}

// listener is a server the process runs: an httpserver.Server (WithServer,
// WithGateway) or the gRPC server (WithGRPC). Addr is what Components reports.
type listener interface {
	worker.Runnable
	Addr() string
}

// New builds the application a command asked for: the dependency container,
// then the options it lists (see options.go), in that order. Without options
// it builds the container only. Nothing starts here — app.Run does that.
//
// What New builds registers its cleanup with c, which the caller closes: the
// command hands it to app.Run, a test closes it in t.Cleanup. A failed New
// closes c itself, since app.Run never runs: an initializer or an option that
// returns an error, or that panics — a dim provider panics when it cannot
// build, e.g. the DB pool with Postgres down. The panic then goes on. A nil c
// is refused.
func New(ctx context.Context, c *closer.Closer, opts config.ServerOpts, log *slog.Logger, options ...Option) (_ *App, err error) {
	if c == nil {
		return nil, errors.New("server: New needs a closer")
	}
	built := false
	defer func() {
		if !built {
			err = errors.Join(err, c.CloseSync())
		}
	}()

	d, err := initDeps(c, opts, log)
	if err != nil {
		return nil, err
	}
	a := &App{opts: opts, log: log, d: d, closer: c}
	for _, add := range options {
		if err := add(ctx, a); err != nil {
			return nil, err
		}
	}
	built = true
	return a, nil
}

// Runnables returns the servers, workers and consumers, ready to hand to
// app.Run (which owns the signal context and the worker.Group, and closes the
// closer).
func (a *App) Runnables() []worker.Runnable {
	rs := make([]worker.Runnable, 0, len(a.servers)+len(a.workers)+len(a.consumers))
	for _, s := range a.servers {
		rs = append(rs, s)
	}
	rs = append(rs, a.workers...)
	return append(rs, a.consumers...)
}

// Components is what the process runs, as its command composed it: where it
// listens and how many workers and consumers it has. The command logs it at
// startup and GET /debug/components serves it, so a pod tells what it does.
type Components struct {
	Servers   []string `json:"servers"`
	Workers   int      `json:"workers"`
	Consumers int      `json:"consumers"`
}

// Components reports what Runnables returns — kill switches included.
func (a *App) Components() Components {
	addrs := make([]string, 0, len(a.servers))
	for _, s := range a.servers {
		addrs = append(addrs, s.Addr())
	}
	return Components{Servers: addrs, Workers: len(a.workers), Consumers: len(a.consumers)}
}

// initWorkers registers the background work: the domain loops with the queue
// backlog and — when the broker is enabled — the workers of the queue of
// events, which publish the events scheduled with the domain writes, and the
// keeper of the partitions of widget_event_log.
//
// Run it as a single replica: these loops poll the same rows, so extra replicas
// only add database load (and any wall-clock job would fire twice).
//
// Worker.Disabled and Broker.Enabled() are configuration, not composition: the
// command decides whether WithWorkers is in its list at all, the switches decide
// which of its workers start.
func (a *App) initWorkers(ctx context.Context) error {
	if !a.opts.Worker.Disabled {
		// The workers of the import queue record skit_queue_* and
		// skit_worker_* on the process registry, the backlog gauges included.
		imports, err := a.d.WidgetImport(ctx).Workers(widgetimport.Config{
			Interval:  a.opts.Worker.Interval,
			BatchSize: a.opts.Worker.BatchSize,
			Metrics:   a.d.Metrics,
		})
		if err != nil {
			return err
		}
		// The widget-count poller refreshes the cached count served by
		// GET /widgets/count; it is a worker.Runnable. skitx_widget_count reads
		// the same cache on scrape, so it is registered only where the poller runs.
		count := a.d.WidgetCount(ctx)
		widget.CountGauge(a.d.Metrics, count.Current)
		a.workers = append(a.workers, imports...)
		a.workers = append(a.workers, count)
	}
	if !a.opts.Broker.Enabled() {
		return nil
	}

	// The workers of the queue of events record skit_queue_*{queue="events"}
	// and skit_worker_* on the process registry, next to the HTTP/gRPC and
	// business metrics. An event routed there with no handler would go to the
	// dead letters, so the routes are checked first.
	events := a.d.Events(ctx)
	if err := a.d.Registry(ctx).Check(deps.EventsQueue, events); err != nil {
		return err
	}
	workers, err := queue.Workers(a.d.Logger, a.d.Queue(ctx), outbox.Config(deps.EventsQueue),
		events.Handle, queue.WithMetrics(a.d.Metrics))
	if err != nil {
		return err
	}
	a.workers = append(a.workers, workers...)

	// The consumer records the events into widget_event_log, partitioned by
	// month. The keeper makes the partitions of this month and the next at the
	// start and checks them every hour; its runs on several replicas take their
	// turns. skit_worker_*{worker="widget-event-log-partitions"} tells when it
	// last succeeded.
	keeper, err := widgetaudit.Partitions(a.d.Logger, a.d.DB(ctx), a.opts.Broker.LogRetention)
	if err != nil {
		return err
	}
	a.workers = append(a.workers, worker.NewLoop(a.d.Logger, worker.LoopConfig{
		Name:               "widget-event-log-partitions",
		Interval:           time.Hour,
		ImmediateFirstTick: true,
		Metrics:            a.d.Metrics,
	}, keeper.Maintain))
	return nil
}

// initConsumers registers the queue consumers — the receiving half of the
// reliable publish->consume pipeline whose sending half (the workers of the
// queue of events) belongs to initWorkers. Competing consumers, so more than one replica is safe.
func (a *App) initConsumers(ctx context.Context) error {
	if !a.opts.Broker.Enabled() {
		return nil
	}

	recorder := widgetaudit.New(a.d.Logger, a.d.DB(ctx))
	// dedup runs each message once per consumer queue: a redelivery of a
	// handled message is acked without the handler. Here it shows the wrapper
	// only — the recorder writes to its own database and is exactly-once by
	// its ON CONFLICT already.
	handle := idempotency.Handler(a.d.Dedup(ctx), a.opts.Broker.Queue, recorder.Handle)
	// The consumer records every message as a consumer span that continues the
	// trace of the request that created the event, and in skit_broker_* on the
	// process registry.
	consumer, err := rabbitmq.NewConsumer(a.d.Logger, a.d.BrokerConn(ctx), rabbitmq.ConsumerConfig{
		Queue:          a.opts.Broker.Queue,
		Exchange:       a.opts.Broker.Exchange,
		RoutingKeys:    []string{widget.EventWidgetCreated},
		Name:           "widget-audit",
		Metrics:        a.d.Metrics,
		TracerProvider: a.d.TracerProvider,
	}, handle)
	if err != nil {
		return err
	}
	a.consumers = append(a.consumers, consumer)
	return nil
}

// buildGateway builds the grpc-gateway brick on addr — a JSON/HTTP proxy in
// front of the gRPC server listening on grpcAddr. The dialed gRPC connection is
// released with the closer of the app.
func buildGateway(ctx context.Context, a *App, addr, grpcAddr string) (*httpserver.Server, error) {
	// The feature owns its generated gateway registrar behind the
	// grpcgateway.HandlerRegistrar seam (widgetgrpc.Handler.RegisterGateway), so
	// this orchestrator does not import the generated widgetv1 package.
	gw, err := grpcgateway.New(ctx, grpcgateway.Config{
		Endpoint:       dialTarget(grpcAddr),
		TracerProvider: a.d.TracerProvider,
	}, a.d.WidgetGRPC(ctx).RegisterGateway)
	if err != nil {
		return nil, err
	}
	a.closer.AddNamed("grpc gateway", gw.Close)
	// Trace opens the server span of every gateway request; the gateway names
	// it after the route it matched.
	traced := middleware.Trace(middleware.TraceConfig{TracerProvider: a.d.TracerProvider})(gw)
	return httpserver.New(httpserver.Config{
		Name:            "gateway-server",
		Addr:            addr,
		ShutdownTimeout: a.opts.GRPC.ShutdownTimeout,
		Logger:          a.log,
	}, traced), nil
}

// dialTarget makes a listen address dialable: ":9090" -> "localhost:9090".
func dialTarget(addr string) string {
	if strings.HasPrefix(addr, ":") {
		return "localhost" + addr
	}
	return addr
}

// readiness builds the readiness handler (DB ping).
func readiness(d *deps.Deps) http.Handler {
	return health.Readiness(2*time.Second, health.NamedChecker{
		Name: "postgres",
		Check: func(ctx context.Context) error {
			return d.DB(ctx).PingContext(ctx)
		},
	})
}

// Handler builds the technical and the business routes on one router — the
// Debug and Install route sets, assembled by the same code as WithServer.
// Exported so integration tests can drive the HTTP stack via httptest; the
// test closes c when it ends.
func Handler(ctx context.Context, c *closer.Closer, opts config.ServerOpts, log *slog.Logger) (http.Handler, error) {
	a, err := New(ctx, c, opts, log)
	if err != nil {
		return nil, err
	}
	return a.handler(ctx, Debug, Install), nil
}

// GRPCServer builds the gRPC server with the widget service registered.
// Exported so integration tests can serve it on a bufconn or local listener;
// the test closes c when it ends.
func GRPCServer(ctx context.Context, c *closer.Closer, opts config.ServerOpts, log *slog.Logger) (*grpcserver.Server, error) {
	a, err := New(ctx, c, opts, log)
	if err != nil {
		return nil, err
	}
	return buildGRPCServer(ctx, opts.GRPC, a.d), nil
}

// initDeps builds the Deps container and runs the initializers (registering
// cleanups with c).
func initDeps(c *closer.Closer, opts config.ServerOpts, log *slog.Logger) (*deps.Deps, error) {
	d := &deps.Deps{Opts: opts, Logger: log, Metrics: metrics.New()}
	if err := app.InitDepsWith(c, d, deps.Initializers); err != nil {
		return nil, err
	}
	return d, nil
}

func buildGRPCServer(ctx context.Context, cfg config.GRPC, d *deps.Deps) *grpcserver.Server {
	const miB = 1 << 20
	gs := grpcserver.New(
		d.Logger, grpcserver.Config{
			Addr:             cfg.Addr,
			ShutdownTimeout:  cfg.ShutdownTimeout,
			EnableReflection: cfg.Reflection,
			Errors:           errorPolicy(ctx, d),
			Metrics:          d.Metrics,
			// Performance: messages use the protobuf Opaque API (edition 2023);
			// tune transport here.
			MaxRecvMsgSize: cfg.MaxRecvMiB * miB,
			MaxSendMsgSize: cfg.MaxSendMiB * miB,
			Keepalive: grpcserver.KeepaliveConfig{
				MaxConnectionIdle:   15 * time.Minute,
				Time:                2 * time.Minute,
				Timeout:             20 * time.Second,
				MinTime:             10 * time.Second,
				PermitWithoutStream: true,
			},
			TracerProvider: d.TracerProvider,
		},
	)
	// Each feature owns its generated RegisterXxxServer call behind the
	// grpcserver.Service seam, so this orchestrator does not register services
	// by hand — it just hands them the registrar (mirrors the REST Install).
	gs.Install(d.WidgetGRPC(ctx))
	return gs
}
