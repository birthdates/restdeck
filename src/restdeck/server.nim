import std/[asynchttpserver, asyncdispatch, json, strutils, times]

proc startDemoServer*(port: int = 8787) =
  ## Runs a lightweight local HTTP echo server so the demo collection works offline.
  let server = newAsyncHttpServer()
  let startTime = epochTime()

  proc cb(req: Request) {.async, gcsafe.} =
    let hdrs = newHttpHeaders([
      ("Content-Type", "application/json"),
      ("X-Powered-By", "restdeck-echo/0.1.0"),
      ("Cache-Control", "no-store")
    ])
    let path = req.url.path
    if path == "/health":
      let payload = %*{
        "status": "healthy",
        "service": "restdeck-echo",
        "version": "0.1.0",
        "uptimeSec": int(epochTime() - startTime),
        "checks": {"storage": "ok", "templates": "ok", "echo": "ready"}
      }
      await req.respond(Http200, payload.pretty(2), hdrs)
    elif path == "/users":
      let payload = %*{
        "count": 3,
        "query": req.url.query,
        "users": [
          {"id": 1, "handle": "liam", "role": "admin", "active": true},
          {"id": 2, "handle": "ada", "role": "engineer", "active": true},
          {"id": 3, "handle": "grace", "role": "architect", "active": false}
        ]
      }
      await req.respond(Http200, payload.pretty(2), hdrs)
    elif path == "/items" and req.reqMethod == HttpPost:
      var parsedBody = %*{}
      if req.body.len > 0:
        try:
          parsedBody = parseJson(req.body)
        except CatchableError:
          parsedBody = %*{"raw": req.body}
      let payload = %*{
        "created": true,
        "id": 101,
        "item": parsedBody,
        "receivedAt": now().format("yyyy-MM-dd HH:mm:ss")
      }
      await req.respond(Http201, payload.pretty(2), hdrs)
    else:
      var reqHdrs = newJObject()
      for k, v in req.headers.pairs:
        reqHdrs[k] = %v
      let payload = %*{
        "method": $req.reqMethod,
        "path": path,
        "query": req.url.query,
        "headers": reqHdrs,
        "body": req.body,
        "echo": true
      }
      await req.respond(Http200, payload.pretty(2), hdrs)

  echo "restdeck demo echo server listening on http://127.0.0.1:" & $port
  echo "Press Ctrl+C to stop."
  waitFor server.serve(Port(port), cb, address = "127.0.0.1")
