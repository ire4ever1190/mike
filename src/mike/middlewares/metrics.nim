## Adds integration with [nim-metrics](https://github.com/status-im/nim-metrics) so that any metrics collected are exposed.
## Make sure you compile with `-d:metrics` to see the metrics


import ../[app, context, errors]

import std/[asyncdispatch, uri, macros, times, monotimes]

import pkg/metrics

type
  RequestStart = ref object of RootObj
    startedAt: MonoTime

proc addMetrics*(app: var App, route: static[string] = "/metrics", registry = defaultRegistry) =
  ## Serves prometheous style metrics endpoint at `route`.
  ## Serves all metrics provided, and also adds extra that are similar to [OTLP http server](https://opentelemetry.io/docs/specs/semconv/http/http-metric)
  # I am too lazy to workaround a Nim bug where the declare* templates just weren't running..?
  # So defining them myself
  when defined(metrics):
    let active_requests = newGauge(
      "http_server_active_requests",
      "Number of active HTTP server requests",
      registry = registry,
      labels = ["http_request_method"]
    )
    let request_duration = newHistogram(
      "http_server_request_duration_seconds",
      "Duration of HTTP server requests",
      registry = registry,
      labels = ["http_request_method", "http_route", "http_response_status_code"]
    )

    app.get(route) do (ctx: Context) -> string:
      ctx.response.headers["Content-Type"] = "text/plain; version=0.0.4"
      return $registry

    app.beforeEach do (ctx: Context) {.async.}:
      ctx &= RequestStart(startedAt: getMonoTime())
      active_requests.inc(labelValues = [$ctx.httpMethod])

    app.afterEach do (ctx: Context, err: ref Exception) {.async.}:
      active_requests.dec(labelValues = [$ctx.httpMethod])
      let elapsed = getMonoTime() - ctx[RequestStart].startedAt
      request_duration.observe(
        elapsed.inNanoseconds.float64 / 1_000_000_000.0,
        # TODO: Get the route key i.e. get the path variable, not the actual value (less cardinality)
        labelValues = [$ctx.httpMethod, $ctx.url, $ctx.status.ord]
      )
  else:
    return
