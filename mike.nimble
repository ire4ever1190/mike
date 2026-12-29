# Package

version = "2.4.0"
author = "Jake Leahy"
description = "A very simple micro web framework"
license = "MIT"
srcDir = "src"

skipDirs = @["tests"]
skipFiles = @["benchmark.nim"]

# Dependencies
requires "nim >= 2.2.4"
requires "zippy >= 0.10.3"
requires "httpx >= 0.3.8"
requires "powpow[io_uring]#9592c9766d99c9a2861fd80a2f7516b390e6c271"
requires "chronicles >= 0.12.0"
requires "metrics >= 0.2.3"
requires "https://github.com/ire4ever1190/casserole >= 0.3.0"
requires "https://github.com/ire4ever1190/nort >= 0.7.1"

task ex, "Runs the example":
  selfExec "c -f -d:debug -r example"
