## Adds integration with [nim-metrics](https://github.com/status-im/nim-metrics) so that any metrics collected are exposed.
## Make sure you compile with `-d:metrics` to see the metrics


import ../[app, context, errors]

import std/[asyncdispatch, uri]

import pkg/[metrics]
declareGauge http_server_active_requests, "Number of active HTTP server requests"

proc addMetrics*(app: var App, route: static[string] = "/metrics", registry = defaultRegistry) =
  ## Serves prometheous style metrics endpoint at `route`.
  ## Serves all metrics provided, and also adds extra that are similar to [OTLP http server](https://opentelemetry.io/docs/specs/semconv/http/http-metric)


  app.get(route) do (ctx: Context) -> string:
    ctx.response.headers["Content-Type"] = "text/plain; version=0.0.4"
    return $registry

  app.beforeEach do (ctx: Context) {.async.}:
    http_server_active_requests.inc()

  app.afterEach do (ctx: Context, err: ref Exception) {.async.}:
    http_server_active_requests.dec()
