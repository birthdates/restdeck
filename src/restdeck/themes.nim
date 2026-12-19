import ./types

const Reset* = "\e[0m"
const Bold* = "\e[1m"
const Dim* = "\e[2m"

proc getTheme*(id: ThemeId): Theme =
  case id
  of thDark:
    Theme(
      id: thDark,
      name: "Dark (Catppuccin)",
      border: "\e[38;5;60m",
      title: "\e[1;38;5;111m",
      accent: "\e[38;5;117m",
      muted: "\e[38;5;244m",
      text: "\e[38;5;252m",
      highlightBg: "\e[48;5;238m",
      highlightFg: "\e[1;38;5;255m",
      okColor: "\e[38;5;114m",
      warnColor: "\e[38;5;221m",
      errColor: "\e[38;5;204m",
      keyColor: "\e[38;5;111m",
      strColor: "\e[38;5;114m",
      numColor: "\e[38;5;215m",
      boolColor: "\e[38;5;183m",
      nullColor: "\e[38;5;244m",
      getColor: "\e[1;38;5;114m",
      postColor: "\e[1;38;5;221m",
      putColor: "\e[1;38;5;111m",
      delColor: "\e[1;38;5;204m"
    )
  of thNord:
    Theme(
      id: thNord,
      name: "Nord",
      border: "\e[38;5;67m",
      title: "\e[1;38;5;110m",
      accent: "\e[38;5;116m",
      muted: "\e[38;5;245m",
      text: "\e[38;5;254m",
      highlightBg: "\e[48;5;239m",
      highlightFg: "\e[1;38;5;255m",
      okColor: "\e[38;5;108m",
      warnColor: "\e[38;5;222m",
      errColor: "\e[38;5;174m",
      keyColor: "\e[38;5;110m",
      strColor: "\e[38;5;108m",
      numColor: "\e[38;5;176m",
      boolColor: "\e[38;5;116m",
      nullColor: "\e[38;5;244m",
      getColor: "\e[1;38;5;108m",
      postColor: "\e[1;38;5;222m",
      putColor: "\e[1;38;5;110m",
      delColor: "\e[1;38;5;174m"
    )
  of thGruvbox:
    Theme(
      id: thGruvbox,
      name: "Gruvbox",
      border: "\e[38;5;101m",
      title: "\e[1;38;5;214m",
      accent: "\e[38;5;142m",
      muted: "\e[38;5;243m",
      text: "\e[38;5;223m",
      highlightBg: "\e[48;5;237m",
      highlightFg: "\e[1;38;5;229m",
      okColor: "\e[38;5;142m",
      warnColor: "\e[38;5;214m",
      errColor: "\e[38;5;167m",
      keyColor: "\e[38;5;109m",
      strColor: "\e[38;5;142m",
      numColor: "\e[38;5;175m",
      boolColor: "\e[38;5;214m",
      nullColor: "\e[38;5;243m",
      getColor: "\e[1;38;5;142m",
      postColor: "\e[1;38;5;214m",
      putColor: "\e[1;38;5;109m",
      delColor: "\e[1;38;5;167m"
    )
  of thHighContrast:
    Theme(
      id: thHighContrast,
      name: "High Contrast",
      border: "\e[38;5;255m",
      title: "\e[1;38;5;51m",
      accent: "\e[1;38;5;226m",
      muted: "\e[38;5;250m",
      text: "\e[38;5;255m",
      highlightBg: "\e[48;5;21m",
      highlightFg: "\e[1;38;5;255m",
      okColor: "\e[1;38;5;46m",
      warnColor: "\e[1;38;5;226m",
      errColor: "\e[1;38;5;196m",
      keyColor: "\e[1;38;5;51m",
      strColor: "\e[38;5;46m",
      numColor: "\e[38;5;226m",
      boolColor: "\e[38;5;201m",
      nullColor: "\e[38;5;250m",
      getColor: "\e[1;38;5;46m",
      postColor: "\e[1;38;5;226m",
      putColor: "\e[1;38;5;51m",
      delColor: "\e[1;38;5;196m"
    )

proc nextTheme*(id: ThemeId): ThemeId =
  case id
  of thDark: thNord
  of thNord: thGruvbox
  of thGruvbox: thHighContrast
  of thHighContrast: thDark

proc verbColor*(t: Theme, verb: HttpVerb): string =
  case verb
  of hvGet, hvHead: t.getColor
  of hvPost: t.postColor
  of hvPut, hvPatch: t.putColor
  of hvDelete: t.delColor

proc statusColor*(t: Theme, code: int): string =
  if code >= 200 and code < 300: t.okColor
  elif code >= 300 and code < 400: t.accent
  elif code >= 400 and code < 500: t.warnColor
  else: t.errColor
