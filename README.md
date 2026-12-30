# GenUI Lab

[![CI](https://github.com/pfonseca/genui-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/pfonseca/genui-lab/actions/workflows/ci.yml)

An agent that builds the UI, an app that owns the catalog, and the seam between
them visible in the code. Four pieces of Flutter's 2026 AI stack in one runnable
POC.

<p align="center">
  <img src="docs/screenshots/01-assistant.png" width="300" alt="Assistant tab: LlmChatView driven by a local agent">
  <img src="docs/screenshots/02-surface.png" width="300" alt="Surface tab: A2UI surface rendered from agent-sent JSON">
</p>

| Piece | Where | What it shows |
| --- | --- | --- |
| **A2UI / GenUI** (`a2ui_flutter`, `a2ui_core`) | `app/lib/surface/` | The agent sends UI as JSON messages; the app renders them from a catalog of its own components. No generated code on the wire. |
| **Flutter AI Toolkit** (`flutter_ai_toolkit`) | `app/lib/assistant/` | `LlmChatView` is the whole chat surface — streaming, history, attachments, voice — behind a swappable `LlmProvider`. |
| **Function calling** | `app/lib/assistant/agent_tools.dart` | Chat changes app state: `addTask`, `completeTask`, `deleteTask`, `listTasks`. One tool contract, two callers. |
| **Genkit Dart** (`genkit`, `genkit_google_genai`) | `server/` | The agent's brain is a Dart server: same tool contract, Gemini behind it, key stays on the server. |

**No API key is required to run it.** The app ships a deterministic local agent,
so a fresh clone demos the whole loop offline. The Genkit server is an option,
not a requirement — and it is where the key lives when you turn it on.

## Why the key is on the server

The app posts `{prompt, tasks}` to `/chat` and gets back `{reply, ops}`. The key
never enters the APK, the web bundle, or this repo:

```bash
# server-side only
export GEMINI_API_KEY=...        # AI Studio's free tier is enough for a demo
dart run bin/server.dart --port 8080 --live
```

A key shipped inside a Flutter app is recoverable from the binary in under a
minute — obfuscation included. If you want a client-side path with no key at
all, that is Firebase AI Logic: Google holds the key and App Check ties calls to
your app. The seam for it is `app/lib/assistant/server_agent.dart` — one
provider swap.

## Run it

The app pins its SDK with FVM (`.fvmrc` → Flutter 3.50.4). Install it once with
`dart pub global activate fvm`, then every command below reads the pin:

```bash
# app, offline mode (default)
cd app
fvm install
fvm flutter pub get
fvm flutter run

# app, talking to the Genkit server
fvm flutter run --dart-define=SERVER=http://localhost:8080
#   Android emulator: http://10.0.2.2:8080

# server
cd server
dart pub get
dart run bin/server.dart --port 8080          # deterministic planner
GEMINI_API_KEY=... dart run bin/server.dart --port 8080 --live
```

## Layout

```
app/lib/
  main.dart                    two tabs, one NavigationBar
  state.dart                   Riverpod: the task store + the server URL
  core/tasks.dart              Task model, TaskStore, the tool-calling surface
  core/theme.dart              one seed colour; light and dark derived from it
  assistant/agent_tools.dart   the functions the model may call
  assistant/local_agent.dart   an LlmProvider that is a deterministic planner
  assistant/server_agent.dart  an LlmProvider that calls the Genkit server
  assistant/chat_tab.dart      LlmChatView wiring
  surface/spec.dart            A2UI v1.0 message builder
  surface/surface_tab.dart     MessageProcessor + A2uiSurface + onAction
app/tool/shots/                renders the README screenshots (not part of CI)
server/
  bin/server.dart              /chat and /surface over dart:io
  lib/planner.dart             offline planner + Genkit/Gemini path
  tool/check.dart              runnable self-check for the planner
```

## How the two tabs meet

Both tabs read the same `TaskStore`. The chat tab mutates it through the tool
layer; the surface tab re-renders from it after every action. That is the point
of the demo: an agent can drive the UI *and* the data, and the app decides what
either is allowed to touch. Every button in the surface comes back through
`onAction`, which is app code — the agent never gets to execute anything.

## Two bugs this POC's tests exist to catch

Both are silent at runtime — the app looks fine and renders nothing:

- **A2UI component ids must be valid UAX #31 identifiers.** `task-1` and
  `open-title` throw `A2uiValidationError` and the surface stays blank. Ids are
  `task1` / `openTitle` here, and a test asserts every referenced child id
  resolves to a component.
- **The catalog id must come from the package, not from memory.** A test pins
  `basicCatalogId` against `basicCatalog().id`, so a package bump fails loudly
  instead of rendering an empty surface.

## What is deliberately missing

- **Persistence, accounts, sync.** Tasks live in memory; `core/tasks.dart` is the
  only file a database would touch.
- **Auth on the server.** One endpoint, no rate limit, no token. Do not expose
  `--live` to the internet as it stands.
- **`a2ui_agent`.** The package that teaches a model to write A2UI is not wired
  in — the app builds the messages itself so the demo is deterministic. Swap
  `surface/spec.dart` for its generator when you want the model choosing layout.
- **On-device models.** The provider seam is the right shape for a MediaPipe /
  Gemma bundle, but the model is a ~1 GB download — out of scope for a
  clone-and-run POC.

## Verified

- `fvm flutter analyze lib test` → no issues.
- `fvm flutter test` → 6/6 passing.
- `dart run tool/check.dart` (server) → planner self-check ok.
- Screenshots rendered from the release web build on Flutter 3.50.4 / Dart 3.14.4.

MIT.
