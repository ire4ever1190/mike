{.used.}

## Basic text handling. Read/writes when the user expects text or hasn't sent a payload

# Needs to be registered last, this is more specific to just strings
import ./generic
import ../types/mediaTypes
import ../helpers/request

proc readTextBody*(ctx: Context, typ: typedesc[string]): Option[string] =
  if not ctx.hasHeader("Content-Type") or ctx.contentType() <= initMediaType("text/*"):
    return some ctx.body()

proc writeTextBody*(ctx: Context, value: string, status: HttpCode, headers: HttpHeaders): bool =
  if not ctx.hasHeader("Accept") or ctx.accepts ~= initMediaType("text/*"):
    ctx.sendImpl(value, status, headers)
    return true

registerContentReader(readTextBody)
registerContentWriter(writeTextBody)
