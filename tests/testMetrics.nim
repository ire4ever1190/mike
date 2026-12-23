import std/[unittest, httpclient, uri, asyncdispatch, strutils]

import mike
import mike/middlewares/metrics
import pkg/metrics
import ./utils

var app = initApp()

declareCounter myCounter, "an example counter"

app.addMetrics()

app.test() do (base: URI, client: AsyncHttpClient) {.async.}:
  test "Metrics load":
    let body = await client.getContent(base / "metrics")
    check "myCounter" in body

  test "Metrics stay updated":
    {.gcsafe.}: myCounter.inc()
    let body = await client.getContent(base / "metrics")
    check "myCounter_total 1.0" in body
