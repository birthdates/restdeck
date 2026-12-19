import std/[strformat, strutils, terminal]
import ./types, ./themes, ./templating, ./jsonfmt, ./storage, ./http_client

proc padRight(s: string, width: int): string =
  if s.len >= width:
    return s[0 ..< width]
  s & repeat(' ', width - s.len)

proc truncate(s: string, width: int): string =
  if width <= 0:
    return ""
  if s.len <= width:
    return s
  if width <= 3:
    return s[0 ..< width]
  s[0 ..< width - 3] & "..."

proc currentReq(state: AppState): RequestItem =
  state.collections[state.activeCol].requests[state.activeReq]

proc renderFrame*(state: AppState, width: int = 100, height: int = 30): string =
  let t = getTheme(state.config.theme)
  let env = state.activeEnv()
  var lines: seq[string]

  # Header bar
  let titleLeft = fmt" RESTDECK v0.1.0  │  env: {env.name}  │  theme: {t.name} "
  let titleRight = " [?] Help  [t] Theme  [q] Quit "
  let gap = max(1, width - titleLeft.len - titleRight.len)
  lines.add(t.highlightBg & t.highlightFg & titleLeft & repeat(' ', gap) & titleRight & Reset)

  # Split dimensions
  let leftW = 30
  let rightW = max(30, width - leftW - 3)
  let innerH = max(14, height - 4)

  # Build left pane (Collections)
  var leftLines: seq[string]
  let colTitle = if state.activePane == pCollections: t.accent & "▸ Collections" & Reset else: t.title & "  Collections" & Reset
  leftLines.add(colTitle)
  leftLines.add(t.border & "─".repeat(leftW) & Reset)

  for ci, col in state.collections:
    leftLines.add(t.muted & " ▾ " & truncate(col.name, leftW - 3) & Reset)
    for ri, r in col.requests:
      let selected = (ci == state.activeCol and ri == state.activeReq)
      let verbStr = padRight($r.verb, 6)
      let label = truncate(r.name, leftW - 10)
      if selected:
        leftLines.add(t.highlightBg & " " & t.verbColor(r.verb) & verbStr & t.highlightFg & " " & padRight(label, leftW - 8) & Reset)
      else:
        leftLines.add(" " & t.verbColor(r.verb) & verbStr & Reset & " " & t.text & label & Reset)
    leftLines.add("")

  while leftLines.len < innerH:
    leftLines.add("")

  # Build right pane (Request Editor + Response Viewer)
  let req = state.currentReq()
  let resolvedUrl = resolveVars(req.url, env)
  var rightLines: seq[string]
  let edTitle = if state.activePane == pEditor: t.accent & "▸ Request" & Reset else: t.title & "  Request" & Reset
  rightLines.add(edTitle & t.muted & "  [Tab] Pane  [Enter] Send  [m] Method  [e] Env  [u] Undo" & Reset)
  rightLines.add(t.border & "─".repeat(rightW) & Reset)
  rightLines.add(" " & t.verbColor(req.verb) & padRight($req.verb, 6) & Reset & " " & t.text & truncate(resolvedUrl, rightW - 8) & Reset)
  if req.description.len > 0:
    rightLines.add(t.muted & " " & truncate(req.description, rightW - 2) & Reset)

  # Request headers preview
  rightLines.add(t.muted & " Headers (" & $req.headers.len & "):" & Reset)
  for h in req.headers[0 ..< min(3, req.headers.len)]:
    let mark = if h.enabled: t.okColor & "●" & Reset else: t.muted & "○" & Reset
    rightLines.add("   " & mark & " " & t.keyColor & h.key & Reset & ": " & t.text & truncate(resolveVars(h.value, env), rightW - h.key.len - 8) & Reset)

  if req.body.len > 0:
    rightLines.add(t.muted & " Body:" & Reset)
    let bLines = req.body.splitLines()
    for i in 0 ..< min(4, bLines.len):
      rightLines.add("   " & highlightJsonLine(truncate(bLines[i], rightW - 4), t))

  # Divider to Response Viewer
  rightLines.add(t.border & "─".repeat(rightW) & Reset)
  let respHeader = if state.response.ok:
    t.statusColor(state.response.statusCode) & fmt"{state.response.statusCode} {state.response.statusText}" & Reset &
      t.muted & fmt"  │  {state.response.elapsedMs:.2f} ms  │  {state.response.sizeBytes} B" & Reset
  elif state.response.errorMsg.len > 0:
    t.errColor & "ERROR: " & truncate(state.response.errorMsg, rightW - 18) & Reset
  else:
    t.muted & "No response yet — press Enter to send" & Reset

  let rpTitle = if state.activePane == pResponse: t.accent & "▸ Response  " & Reset else: t.title & "  Response  " & Reset
  rightLines.add(rpTitle & respHeader)

  if state.response.ok:
    let src = if state.config.prettyJson and state.response.prettyBody.len > 0: state.response.prettyBody else: state.response.body
    let rLines = src.splitLines()
    let maxBodyLines = max(4, innerH - rightLines.len)
    let startIdx = min(state.scrollOffset, max(0, rLines.len - 1))
    for i in startIdx ..< min(rLines.len, startIdx + maxBodyLines):
      rightLines.add(" " & highlightJsonLine(truncate(rLines[i], rightW - 2), t))
    if state.response.hookOutput.len > 0 and rightLines.len < innerH:
      rightLines.add(t.accent & " Hook: " & truncate(state.response.hookOutput, rightW - 8) & Reset)

  while rightLines.len < innerH:
    rightLines.add("")

  # Combine panes
  lines.add(t.border & "┌" & "─".repeat(leftW) & "┬" & "─".repeat(rightW) & "┐" & Reset)
  for i in 0 ..< innerH:
    let l = if i < leftLines.len: leftLines[i] else: ""
    let r = if i < rightLines.len: rightLines[i] else: ""
    lines.add(t.border & "│" & Reset & l & "\e[" & $(leftW + 2) & "G" & t.border & "│" & Reset & r & "\e[" & $(leftW + rightW + 3) & "G" & t.border & "│" & Reset)
  lines.add(t.border & "└" & "─".repeat(leftW) & "┴" & "─".repeat(rightW) & "┘" & Reset)

  # Status bar
  let stColor = if state.statusIsErr: t.errColor else: t.accent
  lines.add(stColor & " " & truncate(state.statusMsg, width - 2) & Reset)

  # Optional Help Overlay
  if state.showHelp:
    lines.add("")
    lines.add(t.highlightBg & t.highlightFg & " Keyboard Shortcuts: j/k Move │ Enter Send │ Tab Switch Pane │ e Env │ t Theme │ m Verb │ u/r Undo/Redo │ ? Help │ q Quit " & Reset)

  result = lines.join("\n")

proc cycleVerb(v: HttpVerb): HttpVerb =
  case v
  of hvGet: hvPost
  of hvPost: hvPut
  of hvPut: hvPatch
  of hvPatch: hvDelete
  of hvDelete: hvHead
  of hvHead: hvGet

proc runTui*(state: var AppState) =
  eraseScreen()
  hideCursor()
  defer:
    showCursor()
    stdout.write(Reset & "\n")
    stdout.flushFile()

  # Seed first view with a clean offline preview so it feels alive immediately
  if not state.response.ok and state.response.errorMsg.len == 0:
    state.response = syntheticDemoResponse(state.currentReq(), state.activeEnv())

  while true:
    let tw = max(80, terminalWidth())
    let th = max(24, terminalHeight())
    setCursorPos(0, 0)
    eraseScreen()
    stdout.write(renderFrame(state, tw, th))
    stdout.flushFile()

    let ch = getch()
    case ch
    of 'q', 'Q', '\x03':
      saveState(state)
      break
    of '?':
      state.showHelp = not state.showHelp
    of 't', 'T':
      state.config.theme = nextTheme(state.config.theme)
      state.statusMsg = "Switched theme to " & getTheme(state.config.theme).name
      state.statusIsErr = false
      saveState(state)
    of 'j', 'J':
      if state.activePane == pResponse:
        inc state.scrollOffset
      else:
        let col = state.collections[state.activeCol]
        if state.activeReq + 1 < col.requests.len:
          inc state.activeReq
        elif state.activeCol + 1 < state.collections.len:
          inc state.activeCol
          state.activeReq = 0
        state.scrollOffset = 0
        state.statusMsg = "Selected: " & state.currentReq().name
        state.statusIsErr = false
    of 'k', 'K':
      if state.activePane == pResponse:
        state.scrollOffset = max(0, state.scrollOffset - 1)
      else:
        if state.activeReq > 0:
          dec state.activeReq
        elif state.activeCol > 0:
          dec state.activeCol
          state.activeReq = state.collections[state.activeCol].requests.len - 1
        state.scrollOffset = 0
        state.statusMsg = "Selected: " & state.currentReq().name
        state.statusIsErr = false
    of '\t':
      state.activePane = case state.activePane
        of pCollections: pEditor
        of pEditor: pResponse
        of pResponse: pCollections
    of 'e', 'E':
      if state.environments.len > 0:
        var idx = 0
        for i, e in state.environments:
          if e.name == state.config.activeEnv:
            idx = i
            break
        idx = (idx + 1) mod state.environments.len
        state.config.activeEnv = state.environments[idx].name
        state.statusMsg = "Active environment: " & state.config.activeEnv
        state.statusIsErr = false
        saveState(state)
    of 'm', 'M':
      state.pushUndo()
      state.collections[state.activeCol].requests[state.activeReq].verb =
        cycleVerb(state.currentReq().verb)
      state.statusMsg = "Method changed to " & $state.currentReq().verb & " (u to undo)"
      state.statusIsErr = false
      saveState(state)
    of 'u', 'U':
      if state.undoEdit():
        state.statusMsg = "Undid last edit."
        state.statusIsErr = false
      else:
        state.statusMsg = "Nothing to undo."
        state.statusIsErr = false
    of 'r', 'R':
      if state.redoEdit():
        state.statusMsg = "Redid edit."
        state.statusIsErr = false
      else:
        state.statusMsg = "Nothing to redo."
        state.statusIsErr = false
    of '\r', '\n':
      let req = state.currentReq()
      let env = state.activeEnv()
      state.response = executeRequest(req, env, state.config.timeoutMs)
      if not state.response.ok:
        state.statusMsg = state.response.errorMsg
        state.statusIsErr = true
      else:
        state.statusMsg = fmt"{state.response.statusCode} {state.response.statusText} in {state.response.elapsedMs:.2f} ms ({state.response.sizeBytes} bytes)"
        state.statusIsErr = false
        state.history.add(HistoryEntry(
          timestamp: state.response.timestamp,
          verb: req.verb,
          url: resolveVars(req.url, env),
          statusCode: state.response.statusCode,
          elapsedMs: state.response.elapsedMs,
          sizeBytes: state.response.sizeBytes
        ))
        saveState(state)
      state.scrollOffset = 0
    else:
      discard
