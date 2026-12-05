import std/[asyncdispatch, asyncfile, asynchttpserver, mimetypes, os, strutils, uri]

proc getMimeType*(path: string): string =
  let db = newMimetypes()
  result = db.getMimetype(splitFile(path).ext)

  if result.len == 0:
    result = "application/octet-stream"

proc respondError(
    req: Request,
    code: HttpCode,
    message: string,
    extraHeaders: seq[(string, string)] = @[],
) {.async.} =
  var headers = newHttpHeaders(
    @[
      ("Content-Type", "text/plain; charset=utf-8"),
      ("Content-Length", $message.len),
      ("Connection", "close"),
    ] & extraHeaders
  )

  await req.respond(code, message, headers)

proc serveDir*(req: Request, staticDir: string, cacheDays: int) {.async.} =
  # GET / HEAD only
  if req.reqMethod notin {HttpGet, HttpHead}:
    await respondError(req, Http405, "Method Not Allowed", @[("Allow", "GET, HEAD")])
    return

  # URL decode
  var path: string

  try:
    path = decodeUrl(req.url.path)
  except ValueError:
    await respondError(req, Http400, "Bad Request")
    return

  # Path traversal prevention
  if '\0' in path or '\\' in path:
    await respondError(req, Http404, "Not Found")
    return

  for part in path.split('/'):
    if part == "..":
      await respondError(req, Http404, "Not Found")
      return

  # Static root
  let root = expandFilename(staticDir)
  let relative = path.strip(chars = {'/'})
  var filePath = root / relative

  # Directory handling
  if dirExists(filePath):
    if not path.endsWith("/"):
      await respondError(req, Http301, "", @[("Location", path & "/")])
      return

    filePath = filePath / "index.html"

  # File existence
  if not fileExists(filePath):
    await respondError(req, Http404, "Not Found")
    return

  # Resolve symlinks and verify root boundary
  var realPath: string

  try:
    realPath = expandFilename(filePath)
  except OSError:
    await respondError(req, Http404, "Not Found")
    return

  let rootPrefix =
    if root.endsWith($DirSep):
      root
    else:
      root & DirSep

  if not realPath.startsWith(rootPrefix):
    await respondError(req, Http404, "Not Found")
    return

  # Open file asynchronously
  var file: AsyncFile

  try:
    file = openAsync(realPath, fmRead)
  except CatchableError:
    await respondError(req, Http404, "Not Found")
    return

  try:
    let fileSize = file.getFileSize()
    let contentType = getMimeType(realPath)

    var headerPairs = @[
      ("Content-Type", contentType),
      ("Content-Length", $fileSize),
      ("Accept-Ranges", "none"),
      ("Connection", "close"),
    ]

    if cacheDays > 0 and not contentType.startsWith("text/html"):
      headerPairs.add(("Cache-Control", "public, max-age=" & $(cacheDays * 86400)))

    let headers = newHttpHeaders(headerPairs)

    # HEAD: headers only
    if req.reqMethod == HttpHead:
      await req.respond(Http200, "", headers)
      return

    # GET: read binary-safe data
    let body = await file.readAll()

    await req.respond(Http200, body, headers)
  finally:
    file.close()
