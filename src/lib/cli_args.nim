import std/parseopt
import std/strutils

type Cli* = object
  host*: string
  port*: int
  staticDir*: string
  gzip*: bool

proc defaultCli*(): Cli =
  Cli(host: "0.0.0.0", port: 3000, staticDir: "./html", gzip: false)

proc parseArgs*(): Cli =
  result = defaultCli()

  var p = initOptParser()

  while true:
    p.next()

    case p.kind
    of cmdLongOption, cmdShortOption:
      case p.key
      of "host", "H":
        result.host = p.val
      of "port", "p":
        result.port = parseInt(p.val)
      of "static-dir", "s":
        result.staticDir = p.val
      of "gzip", "g":
        result.gzip = true
      else:
        discard
    of cmdEnd:
      break
    else:
      discard
