import mike/contentHandlers/generic
import mike

import std/unittest

proc customReader[T](ctx: Context, typ: typedesc[T]): Option[T] =
  return some default(T)

proc stringReader(ctx: Context, typ: typedesc[string]): Option[string] =
  some "Hello World"

proc customWriter[T](ctx: Context, val: T, code: HttpCode, headers: HttpHeaders): bool =
  return val == default(T)

proc stringWriter(ctx: Context, val: string, code: HttpCode, headers: HttpHeaders): bool =
  return val == "hello"

registerContentReader(customReader)
registerContentWriter(customWriter)
# Test type overloading. These reader require a certain
# type which needs to be taken into considerationm
registerContentReader(stringReader)
registerContentWriter(stringWriter)


suite "Writers":
  test "Loads the default":
    check not writeContent(Context(), 5, Http200, nil) # Default writer, must be default value
  test "Can overload on type":
    check writeContent(Context(), "hello", Http200, nil) # string writer

suite "Readers":
  test "Loads the default":
    check readContent(Context(), int) == some 0
  test "Can overload on type":
    check readContent(Context(), string) == some "Hello World"
