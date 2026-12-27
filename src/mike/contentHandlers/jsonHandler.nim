import ./generic
import ../types/mediaTypes
import ../helpers/request

const isStrictJson* = defined(mike.strictJsonContent)
  ## If defined, it expects `application/json` to be set for `Accept` and `Content-Type`
  ## headers. By default it just assumes the client is always speaking JSON

proc readJsonBody*[T](ctx: Context, typ: typedesc[T]): Option[T] =
  ## Accepts `application/json` payloads sent to the server. Uses
  ## `std/jsonutils` for the conversion. If
  if not isStrictJson or request.contentType <= initMediaType("application/json"):
    some ctx.json(typ)

proc writeJsonBody*[T](ctx: Context, value: T): bool =
  ## Writes `json` as the payload using `std/jsonutils`. This does it for any accept header
  ## unless `-d:mike.strictJsonAccept` is turned on
  if not isStrictJson or ctx.accepts ~= initMediaType("application/json"):
    ctx.response.headers["Content-Type"] = "application/json"
    ctx.send($ctx.toJson())
    return true

registerContentReader(readJsonBody)
registerContentWriter(writeJsonBody)
