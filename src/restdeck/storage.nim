import std/[json, os, tables]
import ./types

proc defaultDataDir*(): string =
  let xdg = getEnv("XDG_CONFIG_HOME")
  if xdg.len > 0:
    return xdg / "restdeck"
  let home = getHomeDir()
  return home / ".config" / "restdeck"

proc demoCollections*(): seq[Collection] =
  @[
    Collection(
      id: "col-demo",
      name: "Demo API (Local Echo)",
      requests: @[
        RequestItem(
          id: "req-health",
          name: "Health Check",
          verb: hvGet,
          url: "{{baseUrl}}/health",
          headers: @[
            KeyValue(key: "Accept", value: "application/json", enabled: true),
            KeyValue(key: "X-Client", value: "restdeck/0.1.0", enabled: true)
          ],
          body: "",
          description: "Verify the local echo server is healthy and check uptime.",
          hookCmd: ""
        ),
        RequestItem(
          id: "req-users",
          name: "List Users",
          verb: hvGet,
          url: "{{baseUrl}}/users?role=admin&limit=10",
          headers: @[
            KeyValue(key: "Authorization", value: "Bearer {{token}}", enabled: true),
            KeyValue(key: "Accept", value: "application/json", enabled: true)
          ],
          body: "",
          description: "Fetch paginated user records with role filtering.",
          hookCmd: ""
        ),
        RequestItem(
          id: "req-create-item",
          name: "Create Item",
          verb: hvPost,
          url: "{{baseUrl}}/items",
          headers: @[
            KeyValue(key: "Content-Type", value: "application/json", enabled: true),
            KeyValue(key: "Authorization", value: "Bearer {{token}}", enabled: true)
          ],
          body: "{\n  \"name\": \"Nim Mechanical Keyboard\",\n  \"price\": 149.99,\n  \"inStock\": true,\n  \"tags\": [\"hardware\", \"nim\"]\n}",
          description: "Create a new catalog item and receive the echoed payload.",
          hookCmd: ""
        ),
        RequestItem(
          id: "req-update-item",
          name: "Update Item",
          verb: hvPut,
          url: "{{baseUrl}}/items/42",
          headers: @[
            KeyValue(key: "Content-Type", value: "application/json", enabled: true)
          ],
          body: "{\n  \"id\": 42,\n  \"status\": \"archived\",\n  \"updatedBy\": \"restdeck\"\n}",
          description: "Replace item #42 with updated metadata.",
          hookCmd: ""
        ),
        RequestItem(
          id: "req-delete-item",
          name: "Delete Item",
          verb: hvDelete,
          url: "{{baseUrl}}/items/42",
          headers: @[
            KeyValue(key: "Authorization", value: "Bearer {{token}}", enabled: true)
          ],
          body: "",
          description: "Delete item #42 by ID.",
          hookCmd: ""
        )
      ]
    ),
    Collection(
      id: "col-public",
      name: "Public APIs",
      requests: @[
        RequestItem(
          id: "req-httpbin-get",
          name: "HTTPBin GET",
          verb: hvGet,
          url: "https://httpbin.org/get?source=restdeck",
          headers: @[
            KeyValue(key: "Accept", value: "application/json", enabled: true)
          ],
          body: "",
          description: "Inspect request headers and query parameters via httpbin.org.",
          hookCmd: ""
        ),
        RequestItem(
          id: "req-gh-zen",
          name: "GitHub Zen",
          verb: hvGet,
          url: "https://api.github.com/zen",
          headers: @[
            KeyValue(key: "User-Agent", value: "restdeck/0.1.0", enabled: true)
          ],
          body: "",
          description: "Fetch a random GitHub design philosophy quote.",
          hookCmd: ""
        )
      ]
    )
  ]

proc demoEnvironments*(port: int = 8787): seq[Environment] =
  var localVars = initOrderedTable[string, string]()
  localVars["baseUrl"] = "http://127.0.0.1:" & $port
  localVars["token"] = "rd_demo_local_token_42"
  localVars["apiVersion"] = "v1"

  var prodVars = initOrderedTable[string, string]()
  prodVars["baseUrl"] = "https://httpbin.org"
  prodVars["token"] = "rd_prod_placeholder"
  prodVars["apiVersion"] = "v2"

  @[
    Environment(name: "local-demo", vars: localVars),
    Environment(name: "production", vars: prodVars)
  ]

proc defaultConfig*(): AppConfig =
  AppConfig(
    theme: thDark,
    activeEnv: "local-demo",
    timeoutMs: 10000,
    followRedirects: true,
    prettyJson: true
  )

proc saveState*(state: AppState) =
  createDir(state.dataDir)

  # Save config
  let cfgNode = %*{
    "theme": $state.config.theme,
    "activeEnv": state.config.activeEnv,
    "timeoutMs": state.config.timeoutMs,
    "followRedirects": state.config.followRedirects,
    "prettyJson": state.config.prettyJson
  }
  writeFile(state.dataDir / "config.json", cfgNode.pretty(2))

  # Save collections
  var colsNode = newJArray()
  for col in state.collections:
    var reqsNode = newJArray()
    for r in col.requests:
      var hdrsNode = newJArray()
      for h in r.headers:
        hdrsNode.add(%*{"key": h.key, "value": h.value, "enabled": h.enabled})
      reqsNode.add(%*{
        "id": r.id,
        "name": r.name,
        "verb": $r.verb,
        "url": r.url,
        "headers": hdrsNode,
        "body": r.body,
        "description": r.description,
        "hookCmd": r.hookCmd
      })
    colsNode.add(%*{"id": col.id, "name": col.name, "requests": reqsNode})
  writeFile(state.dataDir / "collections.json", colsNode.pretty(2))

  # Save environments
  var envsNode = newJArray()
  for e in state.environments:
    var vObj = newJObject()
    for k, v in e.vars.pairs:
      vObj[k] = %v
    envsNode.add(%*{"name": e.name, "vars": vObj})
  writeFile(state.dataDir / "environments.json", envsNode.pretty(2))

  # Save history (last 100 entries)
  var histNode = newJArray()
  let startIdx = max(0, state.history.len - 100)
  for i in startIdx ..< state.history.len:
    let h = state.history[i]
    histNode.add(%*{
      "timestamp": h.timestamp,
      "verb": $h.verb,
      "url": h.url,
      "statusCode": h.statusCode,
      "elapsedMs": h.elapsedMs,
      "sizeBytes": h.sizeBytes
    })
  writeFile(state.dataDir / "history.json", histNode.pretty(2))

proc loadState*(dataDir: string = "", demoPort: int = 8787): AppState =
  let dir = if dataDir.len > 0: dataDir else: defaultDataDir()
  result.dataDir = dir
  result.config = defaultConfig()
  result.collections = demoCollections()
  result.environments = demoEnvironments(demoPort)
  result.demoServerPort = demoPort
  result.statusMsg = "Ready. Press Enter to send request, ? for help, t to switch theme."

  if dirExists(dir):
    let cfgPath = dir / "config.json"
    if fileExists(cfgPath):
      try:
        let j = parseFile(cfgPath)
        let thStr = j{"theme"}.getStr("dark")
        for t in ThemeId:
          if $t == thStr:
            result.config.theme = t
        result.config.activeEnv = j{"activeEnv"}.getStr("local-demo")
        result.config.timeoutMs = j{"timeoutMs"}.getInt(10000)
        result.config.followRedirects = j{"followRedirects"}.getBool(true)
        result.config.prettyJson = j{"prettyJson"}.getBool(true)
      except CatchableError:
        discard

    let colsPath = dir / "collections.json"
    if fileExists(colsPath):
      try:
        let arr = parseFile(colsPath)
        if arr.kind == JArray and arr.len > 0:
          var loaded: seq[Collection]
          for c in arr:
            var col = Collection(id: c{"id"}.getStr(), name: c{"name"}.getStr())
            for r in c{"requests"}:
              var hdrs: seq[KeyValue]
              for h in r{"headers"}:
                hdrs.add(KeyValue(
                  key: h{"key"}.getStr(),
                  value: h{"value"}.getStr(),
                  enabled: h{"enabled"}.getBool(true)
                ))
              col.requests.add(RequestItem(
                id: r{"id"}.getStr(),
                name: r{"name"}.getStr(),
                verb: parseVerb(r{"verb"}.getStr("GET")),
                url: r{"url"}.getStr(),
                headers: hdrs,
                body: r{"body"}.getStr(),
                description: r{"description"}.getStr(),
                hookCmd: r{"hookCmd"}.getStr()
              ))
            loaded.add(col)
          result.collections = loaded
      except CatchableError:
        discard

    let envsPath = dir / "environments.json"
    if fileExists(envsPath):
      try:
        let arr = parseFile(envsPath)
        if arr.kind == JArray and arr.len > 0:
          var loaded: seq[Environment]
          for e in arr:
            var vtab = initOrderedTable[string, string]()
            let vObj = e{"vars"}
            if vObj != nil and vObj.kind == JObject:
              for k, v in vObj.pairs:
                vtab[k] = v.getStr()
            loaded.add(Environment(name: e{"name"}.getStr(), vars: vtab))
          result.environments = loaded
      except CatchableError:
        discard

    let histPath = dir / "history.json"
    if fileExists(histPath):
      try:
        let arr = parseFile(histPath)
        if arr.kind == JArray:
          for h in arr:
            result.history.add(HistoryEntry(
              timestamp: h{"timestamp"}.getStr(),
              verb: parseVerb(h{"verb"}.getStr("GET")),
              url: h{"url"}.getStr(),
              statusCode: h{"statusCode"}.getInt(),
              elapsedMs: h{"elapsedMs"}.getFloat(),
              sizeBytes: h{"sizeBytes"}.getInt()
            ))
      except CatchableError:
        discard

proc activeEnv*(state: AppState): Environment =
  for e in state.environments:
    if e.name == state.config.activeEnv:
      return e
  if state.environments.len > 0:
    return state.environments[0]
  return Environment(name: "default", vars: initOrderedTable[string, string]())
