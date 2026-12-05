import std/[asyncdispatch, asynchttpserver, atomics, nativesockets]

import lib/cli_args
import lib/serve_dir

when defined(posix):
  import std/posix

var shutdownRequested: Atomic[bool]

proc handleCtrlC() {.noconv.} =
  shutdownRequested.store(true, moRelaxed)

when defined(posix):
  proc handleTermination(signal: cint) {.noconv.} =
    shutdownRequested.store(true, moRelaxed)

proc main(cli: Cli) {.async.} =
  var server = newAsyncHttpServer()

  server.listen(Port(cli.port), address = cli.host)

  setControlCHook(handleCtrlC)
  when defined(posix):
    discard signal(SIGTERM, handleTermination)

  echo "Listening on http://", cli.host, ":", cli.port
  echo "Serving: ", cli.staticDir

  proc callback(req: Request) {.async.} =
    await serveDir(req, cli.staticDir, cli.cacheDays)

  var pendingAccept: Future[void]
  while not shutdownRequested.load(moRelaxed):
    if pendingAccept.isNil:
      if server.shouldAcceptRequest():
        pendingAccept = server.acceptRequest(callback)
      else:
        await sleepAsync(500)
    elif pendingAccept.finished:
      await pendingAccept
      pendingAccept = nil
    else:
      await sleepAsync(100)

  server.close()

when isMainModule:
  waitFor main(parseArgs())
