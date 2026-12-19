import std/[httpclient, json, monotimes, osproc, strutils, times, uri]
import ./types, ./templating, ./jsonfmt

proc parseStatusCode*(statusLine: string): tuple[code: int, text: string] =
  let parts = statusLine.split(' ', maxsplit = 1)
  if parts.len >= 1:
    try:
      let code = parseInt(parts[0])
      let text = if parts.len > 1: parts[1] else: ""
      return (code, text)
    except ValueError:
      discard
  (0, statusLine)

proc runHook*(cmd: string, responseBody: string): string =
  if cmd.strip().len == 0:
    return ""
  try:
    let (output, exitCode) = execCmdEx(cmd, input = responseBody)
    if exitCode == 0:
      return output.strip()
    else:
      return "[hook exit " & $exitCode & "] " & output.strip()
  except CatchableError as e:
    return "[hook error] " & e.msg

proc executeRequest*(req: RequestItem, env: Environment, timeoutMs: int = 10000): ResponseData =
  let resolvedUrl = resolveVars(req.url, env)
  let check = validateUrl(resolvedUrl)
  if not check.ok:
    return ResponseData(
      ok: false,
      errorMsg: check.err,
      timestamp: nowIso()
    )

  var client = newHttpClient(timeout = timeoutMs)
  defer: client.close()

  var hdrs = newHttpHeaders()
  for h in req.headers:
    if h.enabled and h.key.strip().len > 0:
      hdrs[h.key.strip()] = resolveVars(h.value, env)
  client.headers = hdrs

  let resolvedBody = resolveVars(req.body, env)
  let meth = case req.verb
    of hvGet: HttpGet
    of hvPost: HttpPost
    of hvPut: HttpPut
    of hvPatch: HttpPatch
    of hvDelete: HttpDelete
    of hvHead: HttpHead

  let t0 = getMonoTime()
  try:
    let resp = client.request(resolvedUrl, httpMethod = meth, body = resolvedBody)
    let elapsed = float(inMicroseconds(getMonoTime() - t0)) / 1000.0
    let (code, statusText) = parseStatusCode(resp.status)
    let rawBody = resp.body
    var respHdrs: seq[KeyValue]
    for k, v in resp.headers.pairs:
      respHdrs.add(KeyValue(key: k, value: v, enabled: true))

    let (pretty, _) = prettyPrintJson(rawBody)
    let hookOut = if req.hookCmd.len > 0: runHook(req.hookCmd, rawBody) else: ""

    result = ResponseData(
      ok: true,
      statusCode: code,
      statusText: statusText,
      elapsedMs: elapsed,
      sizeBytes: rawBody.len,
      headers: respHdrs,
      body: rawBody,
      prettyBody: pretty,
      timestamp: nowIso(),
      hookOutput: hookOut
    )
  except CatchableError as e:
    let elapsed = float(inMicroseconds(getMonoTime() - t0)) / 1000.0
    result = ResponseData(
      ok: false,
      elapsedMs: elapsed,
      errorMsg: "Request failed: " & e.msg,
      timestamp: nowIso()
    )

proc syntheticDemoResponse*(req: RequestItem, env: Environment): ResponseData =
  ## Offline deterministic response used for --demo-snapshot previews and tests.
  let resolvedUrl = resolveVars(req.url, env)
  let parsed = parseUri(resolvedUrl)
  let path = parsed.path

  var payload: JsonNode
  var code = 200
  var statusText = "OK"

  if path == "/health":
    payload = %*{
      "status": "healthy",
      "service": "restdeck-echo",
      "version": "0.1.0",
      "uptimeSec": 1842,
      "checks": {
        "storage": "ok",
        "templates": "ok",
        "tls": "enabled"
      }
    }
  elif path.startsWith("/users"):
    payload = %*{
      "count": 3,
      "role": "admin",
      "users": [
        {"id": 1, "handle": "liam", "active": true},
        {"id": 2, "handle": "ada", "active": true},
        {"id": 3, "handle": "grace", "active": false}
      ]
    }
  elif path == "/items" and req.verb == hvPost:
    code = 201
    statusText = "Created"
    var parsedBody = %*{}
    try:
      if req.body.len > 0:
        parsedBody = parseJson(req.body)
    except CatchableError:
      discard
    payload = %*{
      "created": true,
      "id": 101,
      "item": parsedBody,
      "createdAt": nowIso()
    }
  else:
    payload = %*{
      "method": $req.verb,
      "url": resolvedUrl,
      "path": path,
      "query": parsed.query,
      "echo": true
    }

  let bodyStr = payload.pretty(2)
  ResponseData(
    ok: true,
    statusCode: code,
    statusText: statusText,
    elapsedMs: 1.42,
    sizeBytes: bodyStr.len,
    headers: @[
      KeyValue(key: "Content-Type", value: "application/json", enabled: true),
      KeyValue(key: "X-Powered-By", value: "restdeck/0.1.0", enabled: true),
      KeyValue(key: "Cache-Control", value: "no-store", enabled: true)
    ],
    body: bodyStr,
    prettyBody: bodyStr,
    timestamp: nowIso()
  )
