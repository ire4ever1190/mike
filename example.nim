import src/mike
import strutils
import strformat

#
# Simple routing
#

var http = initApp()

http.get("/") do () -> string:
  "Mike is running!"

http.post("/hello") do (names: Json[seq[string]]) -> string:
  for name in names:
    echo name
  "OK"

http.get("/shutdown") do ():
  quit 0

#
# Custom data
#

type
  Person = ref object of RootObj
    name: string
    age: int

http.beforeGet("/person/:name/:age") do (ctx: Context, name: string, age: int):
  ctx &= Person(
    name: name,
    age: age
  )

http.get("/person/:name/:age") do (person: Data[Person]) -> string:
  fmt"Hello {person.name} aged {person.age}"


http.run()
