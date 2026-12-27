import ./generic
import ../mediaTypes
import ../helpers/request

proc readJsonBody*[T](ctx: Context, typ: typedesc[T]): Option[T] =
  ## Accepts `application/json` payloads sent to the server. Uses
  ## `std/jsonutils` for the conversion
  if request.contentType <= initMediaType("application/json"):
    some ctx.json(typ)

proc writeJsonBody*[T](ctx: Context, value: T): bool =
  ## Writes `json` as the payload using `std/jsonutils`. This does it for any accept header
  ## unless `-d:mike.strictJsonAccept` is turned on
  if not defined("mike.strictJsonAccept") or ctx.accepts ~= initMediaType("application/json"):
    ctx.response.headers["Content-Type"] = "application/json"
    ctx.send($ctx.toJson())
    return true

registerContentReader(readJsonBody)
registerContentWriter(writeJsonBody)
