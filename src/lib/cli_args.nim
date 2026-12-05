import std/parseopt
import std/strutils

type Cli* = object
  host*: string
  port*: int
  staticDir*: string
  cacheDays*: int
  gzip*: bool

proc defaultCli*(): Cli =
  Cli(host: "0.0.0.0", port: 3000, staticDir: "./html", cacheDays: 30, gzip: false)

proc parseArgs*(): Cli =
  result = defaultCli()

  var p = initOptParser(shortNoVal = {'g'}, longNoVal = @["gzip"], mode = LaxMode)

  while true:
    p.next()

    case p.kind
    of cmdLongOption, cmdShortOption:
      case p.key
      of "host", "H":
        result.host = p.val
      of "port", "p":
        try:
          result.port = min(max(parseInt(p.val), 1), 65535)
        except ValueError:
          stderr.writeLine("Ignoring invalid --port value: " & p.val)
      of "static-dir", "s":
        result.staticDir = p.val
      of "cache-days", "c":
        try:
          result.cacheDays = min(max(parseInt(p.val), 0), 3650)
        except ValueError:
          stderr.writeLine("Ignoring invalid --cache-days value: " & p.val)
      of "gzip", "g":
        result.gzip = true
      else:
        discard
    of cmdEnd:
      break
    else:
      discard
