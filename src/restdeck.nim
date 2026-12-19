import std/[monotimes, os, strformat, strutils, times]
import ./restdeck/[types, templating, jsonfmt, themes, storage, http_client, server, tui]

const Version = "0.1.0"

proc printHelp() =
  echo """restdeck v""" & Version & """ — Fast native terminal HTTP/API workbench in pure Nim

Usage:
  restdeck                     Launch interactive TUI with preloaded demo collection
  restdeck list                List all saved collections and requests
  restdeck run <url> [METHOD]  Send a single HTTP request (e.g. GET, POST, PUT, DELETE)
  restdeck demo-server [port]  Start built-in local echo server (default port: 8787)
  restdeck bench               Run reproducible templating & JSON formatting benchmarks
  restdeck --demo-snapshot     Print a live ANSI preview frame with demo data
  restdeck --version           Print version information
  restdeck --help              Show this help message
"""

proc runBench() =
  let env = demoEnvironments()[0]
  let sampleJson = """{"service":"restdeck","version":"0.1.0","ok":true,"items":[1,2,3,4,5],"meta":{"author":"liam","lang":"nim","zeroDeps":true}}"""
  let iterations = 50_000

  let t0 = getMonoTime()
  var acc = 0
  for i in 0 ..< iterations:
    let u = resolveVars("{{baseUrl}}/api/{{apiVersion}}/users?token={{token}}", env)
    acc += u.len
  let resolveMs = float(inMicroseconds(getMonoTime() - t0)) / 1000.0

  let t1 = getMonoTime()
  var jAcc = 0
  let theme = getTheme(thDark)
  for i in 0 ..< 10_000:
    let h = highlightJsonLine(sampleJson, theme)
    jAcc += h.len
  let highlightMs = float(inMicroseconds(getMonoTime() - t1)) / 1000.0

  let t2 = getMonoTime()
  var pAcc = 0
  for i in 0 ..< 10_000:
    let (p, _) = prettyPrintJson(sampleJson)
    pAcc += p.len
  let prettyMs = float(inMicroseconds(getMonoTime() - t2)) / 1000.0

  echo "restdeck Benchmark (Nim " & NimVersion & ")"
  echo repeat('-', 52)
  echo fmt"resolveVars (50k ops):      {resolveMs:8.2f} ms  ({float(iterations) / (resolveMs / 1000.0):.0f} ops/sec)"
  echo fmt"highlightJsonLine (10k):    {highlightMs:8.2f} ms  ({10000.0 / (highlightMs / 1000.0):.0f} ops/sec)"
  echo fmt"prettyPrintJson (10k):      {prettyMs:8.2f} ms  ({10000.0 / (prettyMs / 1000.0):.0f} ops/sec)"
  # Prevent dead-code elimination
  if acc < 0 or jAcc < 0 or pAcc < 0:
    echo "unreachable"

proc main() =
  let args = commandLineParams()
  if args.len > 0:
    case args[0]
    of "--help", "-h", "help":
      printHelp()
      return
    of "--version", "-v", "version":
      echo "restdeck " & Version
      return
    of "bench":
      runBench()
      return
    of "demo-server":
      let port = if args.len > 1: parseInt(args[1]) else: 8787
      startDemoServer(port)
      return
    of "--demo-snapshot":
      var state = loadState()
      state.response = syntheticDemoResponse(state.collections[0].requests[0], state.activeEnv())
      echo renderFrame(state, 96, 26)
      return
    of "list":
      let state = loadState()
      for col in state.collections:
        echo col.name
        for r in col.requests:
          echo fmt"  {($r.verb):<6} {r.name:<20} {r.url}"
      return
    of "run":
      if args.len < 2:
        stderr.writeLine("Error: missing URL. Usage: restdeck run <url> [METHOD]")
        quit(1)
      let url = args[1]
      let verb = if args.len >= 3: parseVerb(args[2]) else: hvGet
      let state = loadState()
      let req = RequestItem(id: "cli", name: "CLI Request", verb: verb, url: url)
      let resp = executeRequest(req, state.activeEnv(), state.config.timeoutMs)
      if not resp.ok:
        stderr.writeLine(resp.errorMsg)
        quit(1)
      echo fmt"HTTP {resp.statusCode} {resp.statusText} ({resp.elapsedMs:.2f} ms, {resp.sizeBytes} bytes)"
      echo resp.prettyBody
      return
    else:
      stderr.writeLine("Unknown command: " & args[0])
      printHelp()
      quit(1)

  var state = loadState()
  runTui(state)

when isMainModule:
  main()
