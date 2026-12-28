import std/[unittest, httpclient, uri, asyncdispatch, strutils]

import mike
import mike/middlewares/[metrics, logging]
import pkg/metrics
import ./utils

var
  app = initApp()
  slowRequestStarted = false

app.get("/slow") do () -> Future[string] {.async.}:
  {.gcsafe.}: slowRequestStarted = true
  await sleepAsync(1000)
  slowRequestStarted = false
  "Done"

declareCounter myCounter, "an example counter"

app.addMetrics()

app.test() do (base: URI, client: AsyncHttpClient) {.async.}:
  proc getMetrics(): Future[string] =
    client.getContent(base / "metrics")

  test "Metrics load":
    check "myCounter" in await getMetrics()

  test "Metrics stay updated":
    {.gcsafe.}: myCounter.inc()
    check "myCounter_total 1.0" in await getMetrics()

  suite "Mike Metrics":
    test "http_server_active_requests":
      check "http_server_active_requests{http_request_method=\"GET\"} 1.0" in await getMetrics() # We are getting the metrics, it will have a request
      let fut = newAsyncHttpClient().getContent(base / "slow")
      while not slowRequestStarted:
        await sleepAsync(0)
      # Slow, plus grabbing the metrics
      check "http_server_active_requests{http_request_method=\"GET\"} 2.0" in await getMetrics()
