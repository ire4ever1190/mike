## Adds integration with [nim-metrics](https://github.com/status-im/nim-metrics) so that any metrics collected are exposed.
## Make sure you compile with `-d:metrics` to see the metrics


import ../[app, context, errors]

import std/[asyncdispatch, uri]

import pkg/[metrics]

proc addMetrics*(app: var App, route: static[string] = "/metrics", registry = defaultRegistry) =
  ## Serves prometheous style metrics endpoint at `route`
  app.get(route) do (ctx: Context) -> string:
    ctx.response.headers["Content-Type"] = "text/plain; version=0.0.4"
    return $registry
