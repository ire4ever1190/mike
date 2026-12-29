import ../context
import httpx
import std/json
import std/jsonutils
import std/options
import std/strformat
import std/net

import ../types/mediaTypes
import ./utils

proc body*(ctx: Context): string {.inline, raises: [].} =
  ## Gets the request body from the request
  ## Returns an empty string if the user sent no body
  ctx.optBody.get("")

proc hasBody*(ctx: Context): bool {.raises: [].} =
  ## Returns `true` if the request has a body
  result = ctx.body != ""

proc json*(ctx: Context): JsonNode =
  ## Parses JSON from the requests body and returns that
  result = ctx.body.parseJson()

proc json*[T](ctx: Context, to: typedesc[T]): T =
  ## Parses JSON from the requests body and then converts it into `T`
  # TODO: Allow the options to be configured
  result.fromJson(
    ctx.json(),
    JOptions(
      allowExtraKeys: true,
      allowMissingKeys: false
    )
  )

proc tryHeader*(ctx: Context, key: string): Option[string] =
  ## See [tryGet]
  ctx.headers.tryGet(key)

proc getHeader*(ctx: Context, key: string): string =
  ## Gets a header from the request with `key`
  let header = ctx.tryHeader(key)
  if header.isNone():
    raise (ref KeyError)(msg: fmt"Header '{key}' is not in request")
  return header.unsafeGet()

proc getHeaders*(ctx: Context, key: string): seq[string] =
  ## Returns all values for a header. Use this if the request contains multiple
  ## headers with the same key. Returns empty if header doesn't exist
  result = (seq[string])(ctx.headers.getOrDefault(key))

proc getHeader*(ctx: Context, key, default: string): string =
  ## Gets a header from the request with `key` and returns `default`
  ## if it cannot be found
  result = $ctx.headers.getOrDefault(key, @[default].HttpHeaderValues)

proc hasHeader*(ctx: Context, key: string): bool {.raises: [].} =
  ## Returns true if the request has header with `key`
  result = ctx.headers.hasKey(key)

proc contentType*(ctx: Context): MediaType =
  ## Returns the [Content-Type](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Content-Type) that
  ## the clients says represents the body. If the client sends nothing then we assume it accepts anything
  ctx.getHeader("Content-Type", "*/*").initMediaType()

proc accepts*(ctx: Context): seq[MediaType] =
  ## Returns what the client [accepts](https://developer.mozilla.org/en-US/docs/Web/HTTP/Reference/Headers/Accept) as
  ## the return content type
  ctx.getHeader("Accept").initMediaTypes()

template fromRequest*(ctx: Context, _: string, result: out IpAddress) =
  ## Context hook for getting [IpAddress](https://nim-lang.org/docs/net.html#IpAddress) of the client
  ## connecting.
  ##
  ## See [ip]
  result = ctx.ip
