import std/[tables, times]

type
  HttpVerb* = enum
    hvGet = "GET"
    hvPost = "POST"
    hvPut = "PUT"
    hvPatch = "PATCH"
    hvDelete = "DELETE"
    hvHead = "HEAD"

  KeyValue* = object
    key*: string
    value*: string
    enabled*: bool

  RequestItem* = object
    id*: string
    name*: string
    verb*: HttpVerb
    url*: string
    headers*: seq[KeyValue]
    body*: string
    description*: string
    hookCmd*: string

  Collection* = object
    id*: string
    name*: string
    requests*: seq[RequestItem]

  Environment* = object
    name*: string
    vars*: OrderedTable[string, string]

  ResponseData* = object
    ok*: bool
    statusCode*: int
    statusText*: string
    elapsedMs*: float
    sizeBytes*: int
    headers*: seq[KeyValue]
    body*: string
    prettyBody*: string
    errorMsg*: string
    timestamp*: string
    hookOutput*: string

  HistoryEntry* = object
    timestamp*: string
    verb*: HttpVerb
    url*: string
    statusCode*: int
    elapsedMs*: float
    sizeBytes*: int

  ThemeId* = enum
    thDark = "dark"
    thNord = "nord"
    thGruvbox = "gruvbox"
    thHighContrast = "high-contrast"

  Theme* = object
    id*: ThemeId
    name*: string
    border*: string
    title*: string
    accent*: string
    muted*: string
    text*: string
    highlightBg*: string
    highlightFg*: string
    okColor*: string
    warnColor*: string
    errColor*: string
    keyColor*: string
    strColor*: string
    numColor*: string
    boolColor*: string
    nullColor*: string
    getColor*: string
    postColor*: string
    putColor*: string
    delColor*: string

  AppConfig* = object
    theme*: ThemeId
    activeEnv*: string
    timeoutMs*: int
    followRedirects*: bool
    prettyJson*: bool

  Pane* = enum
    pCollections
    pEditor
    pResponse

  EditorTab* = enum
    etParams
    etHeaders
    etBody

  ResponseTab* = enum
    rtBody
    rtHeaders
    rtRaw

  UndoSnapshot* = object
    collectionIdx*: int
    requestIdx*: int
    request*: RequestItem

  AppState* = object
    collections*: seq[Collection]
    environments*: seq[Environment]
    history*: seq[HistoryEntry]
    config*: AppConfig
    activePane*: Pane
    activeCol*: int
    activeReq*: int
    editorTab*: EditorTab
    responseTab*: ResponseTab
    response*: ResponseData
    showHelp*: bool
    showHistory*: bool
    showEnvPicker*: bool
    statusMsg*: string
    statusIsErr*: bool
    undoStack*: seq[UndoSnapshot]
    redoStack*: seq[UndoSnapshot]
    dataDir*: string
    scrollOffset*: int
    demoServerPort*: int

proc parseVerb*(s: string): HttpVerb =
  case s
  of "GET", "get": hvGet
  of "POST", "post": hvPost
  of "PUT", "put": hvPut
  of "PATCH", "patch": hvPatch
  of "DELETE", "delete": hvDelete
  of "HEAD", "head": hvHead
  else: hvGet

proc nowIso*(): string =
  now().format("yyyy-MM-dd HH:mm:ss")

proc pushUndo*(state: var AppState) =
  if state.activeCol >= 0 and state.activeCol < state.collections.len and
     state.activeReq >= 0 and state.activeReq < state.collections[state.activeCol].requests.len:
    state.undoStack.add(UndoSnapshot(
      collectionIdx: state.activeCol,
      requestIdx: state.activeReq,
      request: state.collections[state.activeCol].requests[state.activeReq]
    ))
    if state.undoStack.len > 50:
      state.undoStack.delete(0)
    state.redoStack.setLen(0)

proc undoEdit*(state: var AppState): bool =
  if state.undoStack.len == 0:
    return false
  let snap = state.undoStack.pop()
  if snap.collectionIdx < state.collections.len and
     snap.requestIdx < state.collections[snap.collectionIdx].requests.len:
    state.redoStack.add(UndoSnapshot(
      collectionIdx: snap.collectionIdx,
      requestIdx: snap.requestIdx,
      request: state.collections[snap.collectionIdx].requests[snap.requestIdx]
    ))
    state.collections[snap.collectionIdx].requests[snap.requestIdx] = snap.request
    state.activeCol = snap.collectionIdx
    state.activeReq = snap.requestIdx
    return true
  return false

proc redoEdit*(state: var AppState): bool =
  if state.redoStack.len == 0:
    return false
  let snap = state.redoStack.pop()
  if snap.collectionIdx < state.collections.len and
     snap.requestIdx < state.collections[snap.collectionIdx].requests.len:
    state.undoStack.add(UndoSnapshot(
      collectionIdx: snap.collectionIdx,
      requestIdx: snap.requestIdx,
      request: state.collections[snap.collectionIdx].requests[snap.requestIdx]
    ))
    state.collections[snap.collectionIdx].requests[snap.requestIdx] = snap.request
    state.activeCol = snap.collectionIdx
    state.activeReq = snap.requestIdx
    return true
  return false
