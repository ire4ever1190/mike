import pkg/[powpow, casserole]
import std/[
  strtabs,
  httpcore,
  asyncdispatch,
  options,
  uri,
  selectors,
  net,
  strutils
]
import helpers/utils

type
  Response* = ref object
    ## Response to a request
    code*: HttpCode
    headers*: HttpHeaders
    body*: string
    written*: uint

  AsyncHandler* = proc (ctx: Context) {.async, gcsafe.}
    ## Handler for a route

  Context* = ref object of RootObj
    ## Contains all info about the request including the response
    handled*: bool
    response: Response
    request: HttpRequest
    internalResponse: HttpResponse
    pathParams*: StringTableRef
    queryParams*: StringTableRef
    data: seq[RootRef]
    app*: pointer
    # Keep some info from the request or else we will run into issues
    # if we just to access it after httpx has forgotten about it.
    # Probs not needed now on powpow?
    httpMethod*: httpcore.HTTPMethod
    url*: URI

  UseResponse* = object of RootEffect
    ## Effect when writing to the context result

proc response*(x: Context): var Response {.tags: [UseResponse].} =
  ## Returns writeable body for the response
  x.response

proc contains*[T: RootRef](ctx: Context, data: typedesc[T]): bool =
  ## Returns true if `T` is in the context
  runnableExamples:
    type
      Auth = ref object of RootObj
      JWT = ref object of Auth

    var ctx = Context()
    ctx &= Auth()
    # It has auth but we never set a JWT so it doesn't have that
    assert Auth in ctx
    assert JWT notin ctx
  #==#
  for d in ctx.data:
    if d of T:
      return true

proc add*[T: RootRef](ctx: Context, data: T) =
  ## Adds `data` into the context. It must be unique i.e. `setData` cannot be called with two instances of `T` (Use [replace] if you want to overwrite the data)
  runnableExamples:
    var ctx = Context()
    type Auth = ref object of RootObj
    ctx &= Auth()
    doAssertRaises(AssertionDefect):
      ctx &= Auth()
  #==#
  assert T notin ctx, $T & " has already been set for the context"
  ctx.data &= data



proc replace*[T: RootRef](ctx: Context, data: T) =
  ## Replaces `data` in context if its found. Adds normally if not found
  var found = false
  for d in ctx.data.mitems:
    if d of T:
      d = data
      found = true
  if not found:
    ctx.data &= data

proc `[]`*[T: RootRef](ctx: Context, _: typedesc[T]): T =
  ## Gets the value of custom data stored in a context
  runnableExamples:
    import mike
    type
      Account = ref object of RootObj
        balance: int
        id: string

    "/^path" -> beforeGet:
      if ctx.hasHeader("accountID"):
        # Just create default account. This could instead be loaded
        # from the database
        ctx &= Account(
          balance: 9,
          id: ctx.getHeader("accountID")
        )

    "/account" -> get:
      let data = ctx[Account]
      if data != nil:
        ctx.send "Hello " & data.id
      else:
        ctx.send(Http404)
  #==#
  for d in ctx.data:
    if d of T:
      return T(d)

proc `[]`*[T: Option[ref object]](ctx: Context, _: typedesc[T]): T =
  ## Gets the value of custom data stored in a context. If the data
  ## cannot be found then `none(T)` is returned
  runnableExamples:
    import mike
    type
      Account = ref object of RootObj
        balance: int
        id: string

    # There are no before handlers to add the data so it
    # will always return none
    "/accounts" -> get:
      let p = ctx[Option[Account]]
      if p.isNone:
        ctx.send "This account isn't here"
      else:
        ctx.send "Hello " & p.get().id
  #==#
  let d = ctx[T.T]
  if d != nil:
    result = some d

proc newResponse*(): Response =
  ## Creates a new response
  result = Response(
    code: Http200,
    headers: newHttpHeaders(titleCase=true),
    body: ""
  )

proc extractEncodedParams(input: sink string, table: var StringTableRef) {.inline.} =
  ## Extracts the parameters into a table
  for (key, value) in decodeQuery(input):
    table[key] = value

proc newContext*(req: HttpRequest, res: HttpResponse): Context {.inline.}=
  ## Creates a new context
  result = Context(
    handled: false,
    request: req,
    response: newResponse(),
    pathParams: newStringTable(),
    queryParams: newStringTable(),
    internalResponse: res,
    httpMethod: httpcore.HttpMethod(req.httpMethod.ord)
  )
  extractEncodedParams(req.getQuery(), result.queryParams)
  req.getPath().parseUri(result.url)


func allowsBody*(ctx: Context): bool {.inline.} =
  ## Returns true if the request allows a body to be sent
  ctx.httpMethod != HttpHead

proc closed*(ctx: Context): bool {.inline.} =
  ## Returns true if the client has disconnected from the server
  result = ctx.request.getConnectionClose()

proc headers(resp: HttpResponse, headers: Httpheaders): HttpResponse =
  result = resp
  if headers != nil:
    for key, value in headers:
      result = result.header(key, value)

proc formResponse(ctx: Context): HttpResponse =
  ## Adds headers and status into a response
  result = ctx.internalResponse
    .status(ctx.response.code)
    .headers(ctx.response.headers)

proc respond*(ctx: Context, contentLength = none(int)) =
  ## Responds to a request by sending info currently in the context
  var resp = ctx.formResponse()
  if Some(length) ?== contentLength:
    resp = resp.header("Content-Length", $length)
  resp.send(ctx.response.body)

proc sendImpl*(ctx: Context, body: sink string, code: HttpCode, extraHeaders: HttpHeaders = nil) =
    ## Responds to a context and overwrites the status code.
    ## If responding to a `HEAD` or `OPTIONS` request then the body isn't send (But the `Content-Length` is set)
    assert not ctx.handled, "Response has already been sent"
    ctx.formResponse()
      .headers(extraHeaders)
      .send(body)
    ctx.handled = true

proc optBody*(ctx: Context): Option[string] {.inline, raises: [].} =
    ## Returns the request body from the request
    some ctx.request.getBodyString()

proc headers*(ctx: Context): HttpHeaders {.raises: [].} =
  ## Returns Headers for a request
  try:
    ctx.request.getHeaders()
  except KeyError:
    newHttpHeaders()

proc ip*(ctx: Context, useForwarded = false): IpAddress =
  ## Gets the client IP address from the request.
  ## Handles common forwarded headers (if `useForwarded` is true):
  ## - X-Forwarded-For
  ## - X-Real-IP
  ## - CF-Connecting-IP
  ## - X-Client-IP
  ##
  ## Returns the first (leftmost) IP from forwarded headers,
  ## or falls back to the request's IP address if no forwarded header is present.
  # Just default to the direct IP of whats connecting to us
  var ipVal = ctx.request.getClientIp()

  if useForwarded:
    block finding:
      let headers = ctx.headers

      # First try X-Forwarded-For which has some special parsing
      # https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/X-Forwarded-For
      if Some(forwardedFor) ?== headers.tryGet("X-Forwarded-For"):
        # Return the first
        for ip in forwardedFor.split(','):
          ipVal = ip.strip()
          break finding

      # Next try basic headers that just contain a single IP
      const basicHeaders = ["X-Real-IP", "CF-Connecting-IP", "X-Client-IP"]
      for header in basicHeaders:
        if Some(ip) ?== headers.tryGet(header):
          ipVal = ip
          break finding

  # Now we parse it into an actual IP
  return ipVal.parseIpAddress()


proc startStreaming*(ctx: Context, contentLength = none(int)) {.inline.} =
  ## Sends everything but the body to the client. Allows you to start
  ## streaming content to the client.
  ctx.response.body.setLen(0)
  ctx.respond(contentLength)
  ctx.handled = true

proc sendPartial*(ctx: Context, data: sink string) {.inline.} =
  ## Sends some data directly to the client. You must have called [startStreaming] or [send] first
  ## So that the client has recieved headers and status code.
  when not defined(release):
    assert ctx.handled, "You haven't started the response yet"
  # ctx.request.unsafeSend(data)
