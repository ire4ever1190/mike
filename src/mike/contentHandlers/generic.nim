## This contains the generic body parser.
## Different content handlers can be registered that perform content negotatiation to
## be selected.
##
## Every content hander MUST be registered before you import mike or else they wont be used correctly by internal functions
## Lookup is done in reverse order of registration i.e. The last registered content handler is tried first.
##
## `-d:mike.checkContentHandlers` can be set to show all compile errors. Use that when adding a new content reader and trying to
## debug why its not getting used

import ../context

import std/[options, macrocache, macros, httpcore]

export context, options, httpcore

type
  ContentReader*[T] = proc (ctx: Context, typ: typedesc[T]): Option[T]
    ## The implementation must check `ctx` first to see if
    ## it can handle the payload. If it can read it then it should read
    ## it and return a value. If it can't then it returns none

  ContentWriter*[T] = proc (ctx: Context, value: T, status: HttpCode, headers: HttpHeaders): bool
    ## The implementation must first check `ctx` to make sure the client
    ## is expecting the value. If it can then it should write the response
    ## out to the client and return `true` to indicate it has been handled.
    ## If it can't, then it MUST return `false`

const
  # Since they are generic, we need to store the symbols and just bind
  # later when we know what type we are dealing with
  contentReaders = CacheSeq"mike.contentReaders"
  contentWriters = CacheSeq"mike.contentWriters"

  checkAll = defined(mike.checkContentHandlers)

macro registerContentReader*(reader: ContentReader) =
  contentReaders &= reader

macro registerContentWriter*(writer: ContentWriter) =
  contentWriters &= writer

macro writeContent*(ctx: Context, value: typed, code: HttpCode, extraHeaders: HttpHeaders): bool =
  ## Writes `value` to `ctx` by looking through the contentWriters and finding the last registered
  ## writer that can handle it
  var branches: seq[(NimNode, NimNode)]
  for i in countDown(contentWriters.len - 1, 0):
    let
      writer = contentWriters[i]
      expr = quote do:
        when compiles(`writer`(`ctx`, `value`, `code`, `extraHeaders`)) or `checkAll`:
          `writer`(`ctx`, `value`, `code`, `extraHeaders`)
        else:
          false
    branches &= (expr, newLit(true))
  if branches.len == 0:
    raise (ref ValueError)()

  result = if branches.len > 0: newIfStmt(branches).add(nnkElse.newTree(newLit(false)))
           else: newLit(false)
  echo result.toStrLit

macro readContent*[T](ctx: Context, value: typedesc[T]): Option[T] =
  ## Writes `value` to `ctx` by looking through the contentWriters and finding the last registered
  ## writer that can handle it
  var branches: seq[(NimNode, NimNode)]
  for i in countDown(contentReaders.len - 1, 0):
    let
      valIdent = nskLet.genSym("value")
      reader = contentReaders[i]
      expr = quote do:
        when compiles(`reader`(`ctx`, `value`)) or `checkAll`:
          let `valIdent` = `reader`(`ctx`, `value`)
          `valIdent`.isSome()
        else:
          let `valIdent` = none(`value`)
          false
    branches &= (expr, valIdent)

  let def = newCall("none", value)
  result = if branches.len > 0: newIfStmt(branches).add(nnkElse.newTree(def))
           else: def
