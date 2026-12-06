# Package

version       = "2.0.0"
author        = "Jake Leahy"
description   = "A very simple micro web framework"
license       = "MIT"
srcDir        = "src"

skipDirs = @["tests"]
skipFiles = @["benchmark.nim"]


# Dependencies
requires "nim >= 2.2.4"
requires "zippy >= 0.10.3"
requires "httpx >= 0.3.8"
requires "https://github.com/ire4ever1190/powpow#8a336af"
requires "chronicles >= 0.12.0"
requires "https://github.com/ire4ever1190/casserole >= 0.3.0"
requires "https://github.com/ire4ever1190/nort >= 0.4.1"

task ex, "Runs the example":
    selfExec "c -f -d:debug -r example"
