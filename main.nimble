# Package

version = "0.1.0"
author = "2bitcpu"
description = "A new awesome nimble package"
license = "MIT"
srcDir = "src"
binDir = "build"
bin = @["main"]
namedBin["main"] = "tiny-serve"

# Dependencies

requires "nim >= 2.2.12"

task clear, "Remove build artifacts":
  exec "rm -rf build"

task release, "Build a size-optimized release executable":
  exec "nimble build -d:release -d:useMalloc --opt:size --passC:-flto --passL:-flto --passL:-s"

task musl, "Build a size-optimized, statically linked release executable for musl":
  exec "nim c --gcc.exe:musl-gcc --gcc.linkerexe:musl-gcc -d:release -d:useMalloc --opt:size --passC:-flto --passL:-flto --passL:-s --passL:-static --out:build/musl/tiny-serve src/main.nim"
  exec "upx-ucl --best build/musl/tiny-serve"
