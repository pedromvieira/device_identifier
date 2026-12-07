**`device_identifier`** (`DeviceIdentifier`) is spelled correctly.

Drop these three files into the root of your repository so Antigravity has full context, strict licensing guardrails, and an executable phase plan from commit one.

---

### 1. `AGENTS.md`

```markdown
# AGENTS.md — DeviceIdentifier

## Project Goal

Build `device_identifier` (`DeviceIdentifier`), a modern, high-performance, Apache 2.0–licensed Elixir library for User-Agent and Client Hints parsing. It is a **clean-room implementation** that consumes Matomo's external LGPL 3.0 YAML regex databases at build or runtime and provides drop-in public API parity with `UAInspector`.

## Strict Legal & Clean-Room Rules

1. **Apache 2.0 Code Only:** All Elixir code in this repository is licensed under Apache 2.0.
2. **NO PHP Translation:** Never download, read, inspect, or translate Matomo's PHP source code (`device-detector/*.php`). Implement all parsing logic purely from:
   - The YAML regex schemas in `priv/regexes/`
   - Matomo's official YAML test fixtures in `test/fixtures/`
   - Saved `ua_inspector` JSONL snapshots for parity validation
3. **External Data Separation:** Never commit Matomo's `regexes/` or `test/fixtures/` YAML files to git. Both directories must remain gitignored and populated via Mix tasks.
4. **Preserve Upstream Attribution:** When `mix device_identifier.sync` extracts YAML files from a tarball, it must also extract and keep Matomo's `LICENSE` file inside the target database directory.

## Dependency Budget

- **Runtime dependencies:** `yaml_elixir` ONLY.
- **Built-in OTP modules:** Use `:httpc`, `:ssl`, `:public_key`, `:erl_tar`, `:zlib`, `:re`, and `:persistent_term` for networking, tarball extraction, regex compilation, and zero-copy storage.
- **Dev/Test dependencies:** `credo`, `dialyxir`, `ex_doc`, `benchee`, and `jason` (only if Elixir's built-in `JSON` module is not used for JSONL comparison reports).

## Architecture & Coding Standards

- **Elixir Idioms:** Use modern Elixir, `@moduledoc`, `@doc`, and `@spec` on all public functions.
- **Zero-Copy Reads:** Compiled regexes must be stored in `:persistent_term` via `DeviceIdentifier.Store`. `reload/0` must compile the new dataset in an isolated process and swap the `:persistent_term` key atomically.
- **UAInspector API Parity:**
  - Public API module: `DeviceIdentifier`
  - Functions: `parse/1`, `parse/2`, `parse_client/1`, `parse_client/2`, `bot?/1`, `bot?/2`, `desktop?/1`, `desktop?/2`, `mobile?/1`, `mobile?/2`, `hbbtv?/1`, `ready?/0`, `reload/0`.
  - Use `:unknown` (never `nil`) as the sentinel value for unresolved fields (`version`, `brand`, `model`, `type`, `os_family`, `browser_family`).
  - Accept Plug/Conn-style header lists (`[{"sec-ch-ua", "..."}]`) case-insensitively.
- **Pure Parsers:** Keep all modules under `lib/device_identifier/parsers/` pure and stateless, receiving compiled rules from `DeviceIdentifier.Store`.

## Verification Gate (Definition of Done)

Before finishing any task or phase, run and pass all four commands:

1. `mix format --check-formatted`
2. `mix test`
3. `mix credo --strict`
4. `mix dialyzer`

Never relax or skip failing fixture tests to make the suite pass. Fix the parser logic or document the exact upstream PCRE/schema discrepancy.
```

---

### 2. `docs/ARCHITECTURE.md`

````markdown
# DeviceIdentifier Architecture

## Directory Layout

```text
device_identifier/
├── AGENTS.md
├── LICENSE                         # Apache 2.0
├── mix.exs
├── docs/
│   ├── ARCHITECTURE.md
│   └── PLAN.md
├── lib/
│   ├── device_identifier.ex        # Drop-in UAInspector public API
│   ├── device_identifier/
│   │   ├── application.ex          # Supervision tree & startup loader
│   │   ├── config.ex               # Version pin, source_url, database_path
│   │   ├── sync.ex                 # :httpc + :erl_tar downloader/extractor
│   │   ├── compiler.ex             # YAML -> PCRE :re.compile/2 compiler
│   │   ├── store.ex                # :persistent_term read & atomic swap
│   │   ├── client_hints.ex         # Sec-CH-UA-* normalization
│   │   ├── result.ex               # %Result{}, %Result.Bot{}, %OS{}, %Client{}, %Device{}
│   │   └── parsers/
│   │       ├── bot.ex
│   │       ├── os.ex
│   │       ├── client.ex           # Browser, MobileApp, Library, FeedReader, PIM, MediaPlayer
│   │       └── device.ex           # Mobiles, Consoles, Cars, Cameras, Shells, TVs
│   └── mix/tasks/
│       ├── device_identifier.sync.ex
│       ├── device_identifier.sync_fixtures.ex
│       └── device_identifier.compare.ex
└── test/
    ├── fixtures/                   # Gitignored Matomo YAML fixtures
    ├── snapshots/                  # Gitignored legacy ua_inspector JSONL exports
    └── ...
```
````

## Configuration (`DeviceIdentifier.Config`)

```elixir
config :device_identifier,
  version: "6.4.x",                 # Pinned Matomo release tag
  source_url: nil,                  # Optional custom mirror .tar.gz URL (GCS/S3/R2)
  database_path: nil,               # Defaults to Application.app_dir(:device_identifier, "priv/regexes")
  load_on_start: true               # Set false in isolated unit tests if needed

```

- When `source_url` is `nil`, default to:
  `https://github.com/matomo-org/device-detector/archive/refs/tags/#{version}.tar.gz`
- TLS verification must use `:public_key.cacerts_get/0` with `verify: :verify_peer`.

## Regex Compilation (`DeviceIdentifier.Compiler`)

Matomo YAML regexes are pattern fragments. Wrap each fragment with Matomo's boundary prefix before compiling:

```elixir
wrapped = "(?:^|[^A-Z0-9\\-_]|[^A-Z0-9\\-]_|sprd-|MZ-)(?:" <> regex <> ")"
:re.compile(wrapped, [:caseless, :unicode])

```

Implement capture group interpolation (`$1`, `$2`, etc.) and version trimming/normalization as a dedicated helper module.

## Public API & Structs (`DeviceIdentifier.Result`)

Mirror `UAInspector.Result` field names and `:unknown` defaults:

- `%DeviceIdentifier.Result{user_agent, browser_family, client, device, os, os_family}`
- `%DeviceIdentifier.Result.Bot{user_agent, name, category, url, producer}`
- `%DeviceIdentifier.Result.Client{type, name, version, engine, engine_version}`
- `%DeviceIdentifier.Result.Device{type, brand, model}`
- `%DeviceIdentifier.Result.OS{name, version, platform}`

## Bulk Snapshot Comparison (`mix device_identifier.compare`)

Streams a `.jsonl` file of saved `ua_inspector` outputs across CPU cores using `Task.async_stream/3`.

**Input line schema:**

```json
{
  "ua": "Mozilla/5.0 ...",
  "headers": [],
  "expected": {
    "is_bot": false,
    "os": { "name": "Android", "version": "14" },
    "client": { "name": "Chrome Mobile", "version": "124.0" },
    "device": {
      "type": "smartphone",
      "brand": "Samsung",
      "model": "Galaxy S24"
    }
  }
}
```

**Classification buckets:**

1. `exact_match` — All normalized fields match.
2. `resolution_upgrade` — Legacy had `:unknown`; new resolved a concrete value.
3. `resolution_drop` — Legacy had a concrete value; new returned `:unknown` (high-priority bug).
4. `value_mismatch` — Both resolved concrete values, but they differ.

Writes grouped diff signatures (`{field, old_value, new_value}` + counts + sample UAs) to `tmp/compare_report.json`.

````

---

### 3. `docs/PLAN.md`

```markdown
# Execution Plan — DeviceIdentifier

Execute one phase at a time. Run the full Verification Gate (`format`, `test`, `credo --strict`, `dialyzer`) before moving to the next phase.

## Phase 1: Scaffolding, Config, & External Sync
- [ ] Initialize OTP library (`mix new device_identifier --sup`), add Apache 2.0 `LICENSE`, and update `.gitignore` (`priv/regexes/`, `test/fixtures/`, `test/snapshots/`, `tmp/`).
- [ ] Configure `yaml_elixir` (runtime) and `credo`, `dialyxir`, `ex_doc`, `benchee` (dev/test) in `mix.exs`.
- [ ] Implement `DeviceIdentifier.Config`.
- [ ] Implement `DeviceIdentifier.Sync` using `:httpc`, `:ssl`, `:zlib`, and `:erl_tar` to extract only `regexes/**/*.yml` and `LICENSE`.
- [ ] Implement `mix device_identifier.sync` and `mix device_identifier.sync_fixtures`.
- [ ] Write unit tests for `Sync` using a local mock `.tar.gz` archive.
- [ ] Run `mix device_identifier.sync` and `mix device_identifier.sync_fixtures` to verify local extraction.

## Phase 2: Compiler, `:persistent_term` Store, & Public API Skeleton
- [ ] Define all structs in `DeviceIdentifier.Result` with `@type t()` and `:unknown` defaults.
- [ ] Implement `DeviceIdentifier.Compiler` (YAML loading, boundary-wrapped `:re.compile/2`, and `$1`/`$2` interpolation helpers).
- [ ] Implement `DeviceIdentifier.Store` backed by `:persistent_term` with atomic `reload/0` and `ready?/0`.
- [ ] Wire `DeviceIdentifier.Application` to load the database on startup (log a warning instead of crashing if `priv/regexes` is not yet synced).
- [ ] Create the `DeviceIdentifier` public API module with all `UAInspector`-compatible function signatures and `@spec`s.

## Phase 3: Fixture-Driven Parser Implementation
For each parser, inspect 20–30 lines of the corresponding YAML file in `priv/regexes/` and `test/fixtures/` first, then implement until the dynamic ExUnit fixture suite passes:
- [ ] `Parsers.Bot` + `bot?/1,2` + bot fixture tests.
- [ ] `Parsers.OS` + OS family mapping + OS fixture tests.
- [ ] `Parsers.Client` (Browser, MobileApp, Library, MediaPlayer, FeedReader, PIM, Browser Engine) + client fixture tests.
- [ ] `Parsers.Device` (Mobiles, Consoles, Cars, Cameras, Portable Media Players, Shell TVs, HbbTV, Desktop/Mobile heuristics) + device fixture tests.
- [ ] `ClientHints` (`Sec-CH-UA-*` header parsing and UA Reduction overrides) + client hint fixture tests.
- [ ] Full combined Matomo fixture suite passing.

## Phase 3.5: Legacy `ua_inspector` Parity Validation
- [ ] Implement `mix device_identifier.compare <path_to_jsonl>` with concurrent streaming and `tmp/compare_report.json` output.
- [ ] Pin `DeviceIdentifier` to the same Matomo YAML version used by the legacy `ua_inspector` snapshot.
- [ ] Run `mix device_identifier.compare` and eliminate `resolution_drop` and `value_mismatch` bugs, adding fixed UAs to `test/regression_test.exs`.
- [ ] Bump to the latest Matomo YAML version, re-run `mix device_identifier.compare`, and review upstream regex changes.

## Phase 4: Performance, Docs, & Release Ergonomics
- [ ] Add a `Benchee` benchmark script covering desktop, mobile, bot, and Client Hints UAs; optimize any slow backtracking regexes or hot paths.
- [ ] Verify 100% `@spec` and `@doc` coverage on public modules (`mix docs`).
- [ ] Write `README.md` with migration guide from `UAInspector`, Dockerfile offline-sync instructions (`RUN mix device_identifier.sync` before `mix release`), and custom mirror `source_url` configuration.

````
