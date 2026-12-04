## Module for generic util helpers that don't fit in other modules

import std/[
  httpcore,
  options
]

func tryGet*(headers: HttpHeaders, key: string): Option[string] =
  ## Attempts to get a header, returns `None` if it doesn't exist
  if headers.hasKey(key):
    return some string(headers[key])

func `&`*(parent, child: HttpHeaders): HttpHeaders =
    ## Merges the child headers with the parent headers and returns them has a new header
    result = parent
    if child != nil:
        for k, v in child:
            result[k] = v

proc toString*(headers: sink HttpHeaders): string =
  ## Converts HttpHeaders into their correct string representation
  if headers.len > 0:
    for key, value in headers.pairs():
      result &= key & ": " & value & "\c\L"
    result.setLen(result.len - 2)
