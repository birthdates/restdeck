import std/[strutils, tables]
import ./types

proc resolveVars*(input: string, env: Environment): string =
  ## Replaces {{variable}} placeholders using the active environment.
  result = newStringOfCap(input.len)
  var i = 0
  while i < input.len:
    if i + 1 < input.len and input[i] == '{' and input[i + 1] == '{':
      let closeIdx = input.find("}}", i + 2)
      if closeIdx != -1:
        let varName = input[i + 2 ..< closeIdx].strip()
        if env.vars.hasKey(varName):
          result.add(env.vars[varName])
        else:
          result.add(input[i .. closeIdx + 1])
        i = closeIdx + 2
        continue
    result.add(input[i])
    inc i

proc findUnresolvedVars*(input: string): seq[string] =
  var i = 0
  while i < input.len:
    if i + 1 < input.len and input[i] == '{' and input[i + 1] == '{':
      let closeIdx = input.find("}}", i + 2)
      if closeIdx != -1:
        let varName = input[i + 2 ..< closeIdx].strip()
        if varName.len > 0 and varName notin result:
          result.add(varName)
        i = closeIdx + 2
        continue
    inc i

proc validateUrl*(url: string): tuple[ok: bool, err: string] =
  let u = url.strip()
  if u.len == 0:
    return (false, "URL cannot be empty")
  if not (u.startsWith("http://") or u.startsWith("https://")):
    return (false, "URL must start with http:// or https:// (got: " & u & ")")
  if u.len <= 8:
    return (false, "URL is missing a hostname")
  (true, "")
