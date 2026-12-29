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

app.get("/:pattern") do (pattern: string) -> string:
  pattern

app.post("/duration") do () -> Future[string] {.async.}:
  await sleepAsync(100)
  "Done"

declareCounter myCounter, "an example counter"

app.addMetrics()

app.test(threads = 1) do (base: URI, client: AsyncHttpClient) {.async.}:
  proc getMetrics(): Future[string] {.async.}=
    result = await client.getContent(base / "metrics")
    checkpoint result

  proc metricValue(metrics: string, prefix: string): float64 =
    for line in metrics.splitLines():
      if line.startsWith(prefix):
        return line.splitWhitespace()[^1].parseFloat()
    raise newException(ValueError, "Metric not found: " & prefix)

  test "Metrics load":
    check "myCounter" in await getMetrics()

  test "Metrics stay updated":
    {.gcsafe.}: myCounter.inc()
    check "myCounter_total 1.0" in await getMetrics()

  suite "Mike Metrics":
    test "http_server_active_requests":
      check "http_server_active_requests{http_request_method=\"GET\"} 1.0" in await getMetrics() # We are getting the metrics, it will have a request
      let slowClient = newAsyncHttpClient()
      let fut = slowClient.getContent(base / "slow")
      while not slowRequestStarted:
        await sleepAsync(0)
      # Slow, plus grabbing the metrics
      check "http_server_active_requests{http_request_method=\"GET\"} 2.0" in await getMetrics()
      check fut.await() == "Done"
      slowClient.close()

    test "http_server_request_duration_seconds":
      check client.postContent(base / "duration").await() == "Done"
      let metrics = await getMetrics()
      check metricValue(metrics, "http_server_request_duration_seconds_count{http_request_method=\"POST\",http_route=\"/duration\",http_response_status_code=\"200\"}") == 1.0
      check metricValue(metrics, "http_server_request_duration_seconds_sum{http_request_method=\"POST\",http_route=\"/duration\",http_response_status_code=\"200\"}") >= 0.1

    test "Pattern is used instead of URL":
      check client.getContent(base / "patpat").await() == "patpat"
      check "/:pattern" in await getMetrics()
