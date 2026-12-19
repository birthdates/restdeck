import std/[json, strutils]
import ./types, ./themes

proc prettyPrintJson*(raw: string): tuple[formatted: string, isJson: bool] =
  let trimmed = raw.strip()
  if trimmed.len == 0:
    return ("", false)
  if trimmed[0] != '{' and trimmed[0] != '[':
    return (raw, false)
  try:
    let node = parseJson(trimmed)
    return (node.pretty(indent = 2), true)
  except JsonParsingError:
    return (raw, false)

proc highlightJsonLine*(line: string, t: Theme): string =
  ## Fast single-line JSON syntax highlighter using ANSI colors.
  result = newStringOfCap(line.len + 32)
  var i = 0
  let n = line.len
  while i < n:
    let c = line[i]
    if c == '"':
      var j = i + 1
      while j < n:
        if line[j] == '\\' and j + 1 < n:
          j += 2
        elif line[j] == '"':
          break
        else:
          inc j
      let token = if j < n: line[i .. j] else: line[i ..< n]
      var k = j + 1
      while k < n and line[k] == ' ':
        inc k
      if k < n and line[k] == ':':
        result.add(t.keyColor & token & Reset)
      else:
        result.add(t.strColor & token & Reset)
      i = j + 1
    elif c == '-' or c in {'0'..'9'}:
      var j = i + 1
      while j < n and line[j] in {'0'..'9', '.', 'e', 'E', '+', '-'}:
        inc j
      result.add(t.numColor & line[i ..< j] & Reset)
      i = j
    elif line[i ..< min(i + 4, n)] == "true":
      result.add(t.boolColor & "true" & Reset)
      i += 4
    elif line[i ..< min(i + 5, n)] == "false":
      result.add(t.boolColor & "false" & Reset)
      i += 5
    elif line[i ..< min(i + 4, n)] == "null":
      result.add(t.nullColor & "null" & Reset)
      i += 4
    else:
      result.add(c)
      inc i
