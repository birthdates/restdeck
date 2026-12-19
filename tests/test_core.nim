import std/[os, strutils, tables, unittest]
import restdeck/[types, templating, jsonfmt, themes, storage, http_client, tui]

suite "restdeck templating":
  test "resolves known variables":
    var env = Environment(name: "test", vars: initOrderedTable[string, string]())
    env.vars["baseUrl"] = "http://127.0.0.1:8787"
    env.vars["token"] = "secret123"
    check resolveVars("{{baseUrl}}/users?t={{token}}", env) == "http://127.0.0.1:8787/users?t=secret123"

  test "preserves unknown variables":
    let env = Environment(name: "empty", vars: initOrderedTable[string, string]())
    check resolveVars("{{missing}}/path", env) == "{{missing}}/path"

  test "finds unresolved variables":
    let vars = findUnresolvedVars("{{a}}/{{b}}/{{a}}")
    check vars == @["a", "b"]

  test "validates URLs":
    check validateUrl("https://example.com").ok
    check validateUrl("http://127.0.0.1:8787/health").ok
    check not validateUrl("").ok
    check not validateUrl("ftp://example.com").ok
    check not validateUrl("http://").ok

suite "restdeck jsonfmt":
  test "pretty prints valid JSON object":
    let (formatted, isJson) = prettyPrintJson("""{"a":1,"b":"hi"}""")
    check isJson
    check formatted.contains("\n")
    check formatted.contains("\"a\": 1")

  test "leaves non-JSON untouched":
    let (formatted, isJson) = prettyPrintJson("plain text response")
    check not isJson
    check formatted == "plain text response"

  test "syntax highlights JSON line with ANSI codes":
    let outStr = highlightJsonLine("""{"ok": true, "count": 42}""", getTheme(thDark))
    check outStr.contains("\e[")
    check outStr.contains("true")
    check outStr.contains("42")

suite "restdeck themes & state":
  test "cycles through all 4 themes":
    check nextTheme(thDark) == thNord
    check nextTheme(thNord) == thGruvbox
    check nextTheme(thGruvbox) == thHighContrast
    check nextTheme(thHighContrast) == thDark

  test "undo and redo request edits":
    var state = loadState(getTempDir() / "restdeck_undo_test")
    let origVerb = state.collections[0].requests[0].verb
    state.pushUndo()
    state.collections[0].requests[0].verb = hvDelete
    check state.collections[0].requests[0].verb == hvDelete
    check state.undoEdit()
    check state.collections[0].requests[0].verb == origVerb
    check state.redoEdit()
    check state.collections[0].requests[0].verb == hvDelete

  test "persists and reloads state from disk":
    let tmpDir = getTempDir() / "restdeck_persist_test"
    defer: removeDir(tmpDir)
    var state = loadState(tmpDir)
    state.config.theme = thGruvbox
    state.history.add(HistoryEntry(
      timestamp: nowIso(),
      verb: hvGet,
      url: "http://127.0.0.1:8787/health",
      statusCode: 200,
      elapsedMs: 1.2,
      sizeBytes: 128
    ))
    saveState(state)
    let reloaded = loadState(tmpDir)
    check reloaded.config.theme == thGruvbox
    check reloaded.history.len == 1
    check reloaded.history[0].statusCode == 200

suite "restdeck demo & rendering":
  test "synthetic demo response returns valid JSON":
    let state = loadState(getTempDir() / "restdeck_render_test")
    let resp = syntheticDemoResponse(state.collections[0].requests[0], state.activeEnv())
    check resp.ok
    check resp.statusCode == 200
    check resp.prettyBody.contains("healthy")

  test "renderFrame produces non-empty TUI output":
    var state = loadState(getTempDir() / "restdeck_frame_test")
    state.response = syntheticDemoResponse(state.collections[0].requests[0], state.activeEnv())
    let frame = renderFrame(state, 96, 26)
    check frame.contains("RESTDECK")
    check frame.contains("Collections")
    check frame.contains("Response")
