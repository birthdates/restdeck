# restdeck

[![CI](https://github.com/birthdates/restdeck/actions/workflows/ci.yml/badge.svg)](https://github.com/birthdates/restdeck/actions/workflows/ci.yml)
[![License: GPL-3.0](https://img.shields.io/badge/License-GPL--3.0-blue.svg)](LICENSE)
[![Nim](https://img.shields.io/badge/Nim-2.0%2B-ffe953.svg)](https://nim-lang.org)

A fast, native terminal **HTTP/API client & request workbench** built in pure Nim with zero external dependencies.

```text
 RESTDECK v0.1.0  │  env: local-demo  │  theme: Dark (Catppuccin)   [?] Help  [t] Theme  [q] Quit
┌──────────────────────────────┬───────────────────────────────────────────────────────────────┐
│▸ Collections                 │  Request  [Tab] Pane  [Enter] Send  [m] Method  [e] Env  [u]  │
│──────────────────────────────│───────────────────────────────────────────────────────────────│
│ ▾ Demo API (Local Echo)      │ GET    http://127.0.0.1:8787/health                           │
│ GET    Health Check          │ Verify the local echo server is healthy and check uptime.     │
│ GET    List Users            │ Headers (2):                                                  │
│ POST   Create Item           │   ● Accept: application/json                                  │
│ PUT    Update Item           │   ● X-Client: restdeck/0.1.0                                  │
│ DELETE Delete Item           │───────────────────────────────────────────────────────────────│
│                              │  Response  200 OK  │  1.42 ms  │  182 B                       │
│ ▾ Public APIs                │ {                                                             │
│ GET    HTTPBin GET           │   "status": "healthy",                                        │
│ GET    GitHub Zen            │   "service": "restdeck-echo",                                 │
└──────────────────────────────┴───────────────────────────────────────────────────────────────┘
```

## Why I built this

Most API clients are either heavyweight Electron apps or bare one-shot CLI flags. I wanted a keyboard-driven, instant-start terminal workbench that feels alive on first launch, ships with a built-in local echo server for offline testing, and compiles down to a single tiny native binary using only the Nim standard library.

## Features

| Feature | Details |
| :--- | :--- |
| **Zero-dependency Nim** | Pure Nim stdlib (`httpclient`, `asynchttpserver`, `json`, `terminal`). |
| **Interactive TUI** | Split-pane Collections / Request / Response view with ANSI colors and `?` help overlay. |
| **Preloaded Demo State** | Ships with a Demo API collection, Public APIs, and `local-demo` / `production` environments. |
| **Built-in Echo Server** | Run `restdeck demo-server` to test GET/POST/PUT/DELETE requests completely offline. |
| **Variable Templating** | Live `{{baseUrl}}`, `{{token}}`, and custom environment variable substitution. |
| **JSON Highlighter** | Fast pretty-printer and ANSI syntax highlighter for JSON responses. |
| **4 Built-in Themes** | Cycle between Dark (Catppuccin), Nord, Gruvbox, and High Contrast with `t`. |
| **Undo / Redo** | Full edit snapshot stack (`u` / `r`) for request mutations. |
| **Local Persistence** | Automatically saves config, collections, environments, and history to `~/.config/restdeck/`. |
| **CLI Mode** | Scriptable commands: `restdeck list`, `restdeck run <url> [METHOD]`, `restdeck bench`. |
| **Response Hooks** | Optional shell command hooks executed on response payloads. |

## Quick Start

```bash
git clone https://github.com/birthdates/restdeck.git
cd restdeck
make release
./bin/restdeck
```

To test requests offline against the built-in local echo server:

```bash
# Terminal 1
./bin/restdeck demo-server

# Terminal 2
./bin/restdeck run http://127.0.0.1:8787/health GET
```

## Keyboard Shortcuts

| Key | Action |
| :--- | :--- |
| `j` / `k` | Move selection / scroll response |
| `Enter` | Send the selected HTTP request |
| `Tab` | Switch active pane (Collections → Request → Response) |
| `m` | Cycle HTTP method (GET / POST / PUT / PATCH / DELETE / HEAD) |
| `e` | Switch active environment |
| `t` | Cycle color theme |
| `u` / `r` | Undo / Redo request edit |
| `?` | Toggle keyboard shortcuts help overlay |
| `q` | Save state and quit |

## Benchmarks

Run `./bin/restdeck bench` (Nim 2.4.4, macOS arm64, `-d:release --opt:speed`):

```text
resolveVars (50k ops):         31.23 ms  (1,600,820 ops/sec)
highlightJsonLine (10k):       34.59 ms  (  289,084 ops/sec)
prettyPrintJson (10k):         35.72 ms  (  279,963 ops/sec)
```

## Testing

```bash
make test
```

## License

GNU General Public License v3.0 — see [LICENSE](LICENSE).
