{.used.}

import ./generic
import ../types/mediaTypes
import ../helpers/request

import std/[json, jsonutils]

const isStrictJson* = defined(mike.strictJsonContent)
  ## If defined, it expects `application/json` to be set for `Accept` and `Content-Type`
  ## headers. By default it just assumes the client is always speaking JSON (unless a header
  ## is sent that specifies otherwise)

proc readJsonBody*[T](ctx: Context, typ: typedesc[T]): Option[T] =
  ## Accepts `application/json` payloads sent to the server. Uses
  ## `std/jsonutils` for the conversion.
  if not (isStrictJson or ctx.hasHeader("Content-Type")) or ctx.contentType() <= initMediaType("application/json"):
    return some ctx.json(typ)

proc writeJsonBody*[T](ctx: Context, value: T, status: HttpCode, headers: HttpHeaders): bool =
  ## Writes `json` as the payload using `std/jsonutils`. This does it for any accept header
  ## unless `-d:mike.strictJsonAccept` is turned on
  if not (isStrictJson or ctx.hasHeader("Accept")) or ctx.accepts ~= initMediaType("application/json"):
    ctx.response.headers["Content-Type"] = "application/json"
    ctx.sendImpl($value.toJson(), status, headers)
    return true

registerContentReader(readJsonBody)
registerContentWriter(writeJsonBody)
