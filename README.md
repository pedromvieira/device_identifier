# DeviceIdentifier

High-performance, **Apache 2.0–licensed** Elixir User-Agent and Client Hints parser with drop-in `UAInspector` API parity.

`DeviceIdentifier` is a **clean-room** implementation that consumes Matomo's external LGPL-3.0 YAML regex databases at build time or runtime and compiles them into `:re.mp()` patterns stored in `:persistent_term` for zero-copy concurrent reads across all BEAM processes.

> **Legal & Data Separation:** No Matomo YAML regex files or test fixtures are bundled in the Hex package or Git repository. `mix device_identifier.sync` downloads only `regexes/**/*.yml` and Matomo's `LICENSE` file (recording version metadata in `METADATA.json`), never `.php` files.

---

## Highlights

- **Single Runtime Dependency (`yaml_elixir` Only):** Uses built-in OTP and Elixir primitives (`:httpc`, `:ssl`, `:public_key`, `:erl_tar`, `:zlib`, `:re`, `:persistent_term`, and `JSON`) — zero legacy HTTP, pool, or JSON dependency bloat.
- **Zero-Copy Concurrent Reads & Atomic Reloads:** Precompiles `:re.mp()` patterns into `:persistent_term` (`DeviceIdentifier.Store`) without Poolboy worker bottlenecks, compiles reloads in an isolated short-lived process (`DeviceIdentifier.reload/0`), and exposes `DeviceIdentifier.database_version/0` & `database_info/0`.
- **Drop-In `UAInspector` API Parity:** Full support for `parse/1,2`, `parse_client/1,2`, `bot?/1,2`, `desktop?/1,2`, `mobile?/1,2`, `hbbtv?/1`, `ready?/0`, `reload/0`, `:unknown` sentinels, case-insensitive HTTP `Sec-CH-UA-*` / `X-Requested-With` headers, and JS `NavigatorUAData` Client Hints maps.
- **Opt-In Pure NVD CPE 2.3 Generation (`DeviceIdentifier.CPE`):** Generates canonical WFN or `:compact` CPE 2.3 entries on demand without altering `%DeviceIdentifier.Result{}`.
- **Built-In Legacy Parity Diffing:** `mix device_identifier.compare` (with optional `--include-cpe`) diffs output concurrently against saved `ua_inspector` JSON/JSONL snapshots.

## Motivation & AI Transparency

`DeviceIdentifier` was built from scratch with AI coding assistance on Elixir `~> 1.18` to provide a modern, drop-in replacement for `UAInspector` without inheriting legacy transitive dependencies or updating dependency chains in an older project whose maintenance status felt uncertain.

To back that up with engineering rigor:

- **Strictly Clean-Room:** No PHP source code was inspected or translated; all rules and behavior derive solely from Matomo's external YAML schemas and official YAML test fixtures.
- **Extensively Verified:** Tested against Matomo's ~39,000+ official YAML fixture cases, deterministic fuzz/invariant checks, `mix credo --strict` (0 issues), Dialyzer (0 errors), and a 109,557-record comparison against historical `ua_inspector` data.

---

## Installation

Add `device_identifier` to your dependencies in `mix.exs`:

```elixir
def deps do
  [
    {:device_identifier, "~> 0.2.0"}
  ]
end
```

### Configuration

Configure `DeviceIdentifier` in `config/config.exs` or `config/runtime.exs`:

```elixir
config :device_identifier,
  version: "6.5.0",        # Pinned Matomo device-detector release tag
  source_url: nil,         # Optional custom .tar.gz mirror URL (S3 / GCS / R2)
  database_path: nil,      # Defaults to Application.app_dir(:device_identifier, "priv/regexes")
  load_on_start: true      # Set false in isolated unit tests if desired
```

---

## Downloading, Syncing, & Displaying Database Version

### CLI Tasks

Download Matomo's YAML regex database and `LICENSE` into `priv/regexes`:

```bash
mix device_identifier.sync
```

The task prints the resolved Matomo tag and download URL before and after syncing, and writes `METADATA.json` alongside `LICENSE`:

```text
Downloading Matomo device-detector v6.5.0 from https://github.com/matomo-org/device-detector/archive/refs/tags/6.5.0.tar.gz...
Synced 21 files (Matomo v6.5.0) into /app/_build/dev/lib/device_identifier/priv/regexes
```

Override the pinned version, archive mirror URL, or output path via flags:

```bash
mix device_identifier.sync --version 6.5.0
mix device_identifier.sync --url https://mirror.example.com/device-detector-6.5.0.tar.gz
mix device_identifier.sync --path /var/lib/device_identifier/regexes
```

Sync Matomo's official YAML test fixtures into `test/fixtures/`:

```bash
mix device_identifier.sync_fixtures
```

### Inspecting the Loaded Database Version at Runtime

Query the active database version and sync metadata stored in `:persistent_term`:

```elixir
DeviceIdentifier.ready?()
#=> true

DeviceIdentifier.database_version()
#=> "6.5.0"

DeviceIdentifier.database_info()
#=> %{
#=>   version: "6.5.0",
#=>   source_url: "https://github.com/matomo-org/device-detector/archive/refs/tags/6.5.0.tar.gz",
#=>   synced_at: "2026-12-07T20:30:00Z"
#=> }
```

### Programmatic Sync & Hot Reload

```elixir
{:ok, info} = DeviceIdentifier.Sync.sync(version: "6.5.0")
#=> {:ok, %{files: 21, path: "...", version: "6.5.0", source_url: "...", synced_at: "..."}}

:ok = DeviceIdentifier.reload()
```

`DeviceIdentifier.reload/0` compiles the new YAML dataset in an isolated short-lived process (immediately reclaiming temporary YAML AST memory on exit) and swaps the `:persistent_term` key atomically. If compilation fails, the previous database remains intact.

### Dockerfile / Offline Release Build

Run `mix device_identifier.sync` during image build before `mix release` so containers boot offline with zero GitHub runtime dependency:

```dockerfile
RUN mix deps.get --only prod
RUN mix compile
RUN mix device_identifier.sync
RUN mix release
```

For air-gapped environments or internal artifact caches, configure `:source_url` to point at an internal `.tar.gz` mirror (S3/GCS/R2) or mount `priv/regexes` and set `:database_path`.

---

## Comparing Against Old `ua_inspector` Data

`DeviceIdentifier.Compare` and `mix device_identifier.compare` let you validate parity against historical `ua_inspector` exports—either a JSON array (`priv/uainspector_examples.json` with `{"user_agent": "...", "data": "<json>"}`) or a `.jsonl` snapshot (`{"ua": "...", "headers": [...], "expected": {...}}`).

### CLI Usage

```bash
# Compares priv/uainspector_examples.json using DeviceIdentifier.parse/2
mix device_identifier.compare priv/uainspector_examples.json

# Also compare opt-in NVD CPE 2.3 identifiers against legacy cpe fields
mix device_identifier.compare priv/uainspector_examples.json --include-cpe

# Compare only client/OS/device without bot reclassification (--mode client)
mix device_identifier.compare priv/uainspector_examples.json --mode client --output tmp/compare_client.json

# Quick sample of the first 5,000 entries showing top 40 diff signatures
mix device_identifier.compare priv/uainspector_examples.json --limit 5000 --top 40
```

### Programmatic Usage

```elixir
# Decode a single raw uainspector_examples.json entry
{:ok, example} = DeviceIdentifier.Compare.decode_example(raw_entry)

# Convert a DeviceIdentifier result into the normalized legacy map shape
legacy_map = DeviceIdentifier.Compare.to_legacy_map(DeviceIdentifier.parse(ua))

# Compare a single entry or an entire file concurrently across CPU cores
comparison = DeviceIdentifier.Compare.compare_entry(raw_entry)
{:ok, report} = DeviceIdentifier.Compare.compare_file("priv/uainspector_examples.json")
IO.puts(DeviceIdentifier.Compare.format_summary(report))
:ok = DeviceIdentifier.Compare.write_report(report, "tmp/compare_report.json")
```

### Comparison Buckets

Every entry is classified into one of four buckets:

1. `exact_match` — All normalized fields (`os`, `client`, `device`, `os_family`, `browser_family`) match.
2. `resolution_upgrade` — Legacy `ua_inspector` returned `"unknown"`, while `DeviceIdentifier` resolved a concrete value.
3. `resolution_drop` — Legacy returned a concrete value, while `DeviceIdentifier` returned `"unknown"`.
4. `value_mismatch` — Both resolved concrete values, but they differ (e.g., newer model names, bot reclassification, or version formatting).

Detailed grouped diff signatures (`field`, `bucket`, `old_value`, `new_value`, `count`, and sample UAs) are written to `tmp/compare_report.json`.

---

## Migration from `UAInspector` & Public API Parity

`DeviceIdentifier` is a drop-in replacement for `UAInspector`'s core parsing API while replacing Poolboy worker pools and multi-key ETS tables with zero-copy `:persistent_term` reads.

### Public API Mapping

| `UAInspector` Function / Module | `DeviceIdentifier` Equivalent | Notes |
| --- | --- | --- |
| `UAInspector.parse/1` | `DeviceIdentifier.parse/1` | Drop-in parity; returns `%DeviceIdentifier.Result{}` or `%DeviceIdentifier.Result.Bot{}` |
| `UAInspector.parse/2` | `DeviceIdentifier.parse/2` | Drop-in parity; accepts Plug/Conn header tuples, maps, or `%ClientHints{}` |
| `UAInspector.parse_client/1` | `DeviceIdentifier.parse_client/1` | Drop-in parity; skips bot detection |
| `UAInspector.parse_client/2` | `DeviceIdentifier.parse_client/2` | Drop-in parity |
| `UAInspector.bot?/1` | `DeviceIdentifier.bot?/1` | Drop-in parity (accepts UA string, `nil`, or parsed struct) |
| `UAInspector.bot?/2` | `DeviceIdentifier.bot?/2` | Drop-in parity |
| `UAInspector.desktop?/1` | `DeviceIdentifier.desktop?/1` | Drop-in parity |
| `UAInspector.desktop?/2` | `DeviceIdentifier.desktop?/2` | Drop-in parity |
| `UAInspector.mobile?/1` | `DeviceIdentifier.mobile?/1` | Drop-in parity |
| `UAInspector.mobile?/2` | `DeviceIdentifier.mobile?/2` | Drop-in parity |
| `UAInspector.hbbtv?/1` | `DeviceIdentifier.hbbtv?/1` | Drop-in parity; returns HbbTV version string or `false` |
| `UAInspector.ready?/0` | `DeviceIdentifier.ready?/0` | Drop-in parity |
| `UAInspector.reload/0` | `DeviceIdentifier.reload/0` | Synchronous isolated-process compile + atomic `:persistent_term` swap |
| `UAInspector.reload/1` | `DeviceIdentifier.Store.reload/1` | Accepts an explicit database directory path |
| `UAInspector.Downloader.download/0` | `DeviceIdentifier.Sync.sync/1` | Downloads and extracts YAML databases + `LICENSE` + `METADATA.json` |
| `mix ua_inspector.download` | `mix device_identifier.sync` | CLI sync task with `--version`, `--url`, `--path` |
| `UAInspector.ClientHints.new/1` | `DeviceIdentifier.ClientHints.from_headers/1` | Case-insensitive header normalization |
| `UAInspector.Config` | `DeviceIdentifier.Config` | `version/0`, `source_url/0,1`, `database_path/0`, `fixtures_path/0`, `load_on_start?/0` |
| `UAInspector.Result.*` | `DeviceIdentifier.Result.*` | Same struct names and `:unknown` defaults (`Result`, `Bot`, `BotProducer`, `Client`, `Device`, `OS`) |
| `UAInspector.Util.OS.family/1` | `DeviceIdentifier.Parsers.OS.family/1` | OS name -> OS family lookup |
| `UAInspector.Util.OS.desktop_only?/1` | `DeviceIdentifier.Parsers.OS.desktop_os?/1` | Desktop OS family check |
| `UAInspector.Util.Browser.family/1` | `DeviceIdentifier.Parsers.Client.family/1` | Browser name -> browser family lookup |
| `UAInspector.Util.Browser.mobile_only?/1` | `DeviceIdentifier.Parsers.Client.mobile_only_browser?/1` | Mobile-only browser check |
| `UAInspector.ShortCodeMaps` | *(Omitted)* | Internal Matomo short codes are resolved directly via `OS.family/1`, `Client.family/1`, and `Compiler` |
| `UAInspector.Pool` / Poolboy | *(Omitted)* | Replaced by lock-free, zero-copy `:persistent_term` reads (`DeviceIdentifier.Store`) |
| *(New)* | `DeviceIdentifier.database_version/0` & `database_info/0` | Inspect active Matomo database version and sync metadata at runtime |
| *(New)* | `DeviceIdentifier.CPE` (`from_result/2`) | Opt-in NVD CPE 2.3 generator keeping `%DeviceIdentifier.Result{}` pure |
| *(New)* | `DeviceIdentifier.Compare` & `mix device_identifier.compare` | Concurrent parity validator (with `--include-cpe`) against legacy `ua_inspector` JSON/JSONL snapshots |

---

## Opt-In NVD CPE 2.3 Generation (`DeviceIdentifier.CPE`)

To preserve strict `UAInspector` parity, `%DeviceIdentifier.Result{}` never embeds CPE metadata directly. When you need NVD Common Platform Enumeration (CPE 2.3) identifiers for vulnerability scanning or asset inventory, pass a parsed result into `DeviceIdentifier.CPE.from_result/2`:

```elixir
result =
  DeviceIdentifier.parse(
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_4_1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36"
  )

%{os: os_cpe, client: client_cpe} = DeviceIdentifier.CPE.from_result(result)
# os_cpe.cpe     => "cpe:2.3:o:apple:macos:14.4.1:*:*:*:*:*:*:*"
# client_cpe.cpe => "cpe:2.3:a:google:chrome:124.0.0.0:*:*:*:*:macos:*:*"

# Compact prefix form (omits trailing wildcards and target attributes):
%{os: compact_os} = DeviceIdentifier.CPE.from_result(result, format: :compact)
# compact_os.cpe => "cpe:2.3:o:apple:macos:14.4.1"
```

### Curated NVD Mapping Philosophy

`DeviceIdentifier.CPE` uses a **curated, NVD-accurate dictionary** (~120+ OSes, browsers, apps, PIMs, media players, and HTTP libraries) rather than guessing `vendor:product` slugs from arbitrary strings:

- **Unmapped obscure entries return `:unknown`** instead of fabricating invalid CPEs, and `%DeviceIdentifier.Result.Bot{}` always returns `%{os: :unknown, client: :unknown}`.
- **Result-aware accuracy fixes over legacy `ua_inspector`:**
  - `Mac`: `apple:mac_os_x` for versions `< 11`, `apple:macos` for versions `>= 11` or `:unknown`.
  - `Windows`: normalized `microsoft:windows_<ver>` (`windows_11`, `windows_10`, `windows_8.1`, `windows_7`, `windows_xp`, etc.) with `version: :unknown`, falling back to `microsoft:windows` when no version is detected (never `microsoft:windows_`). `Windows Phone` -> `microsoft:windows_phone`, `Windows RT` -> `microsoft:windows_rt`.
  - `Microsoft Edge`: `microsoft:edge_chromium` for Blink / version `>= 79`, `microsoft:edge` for legacy EdgeHTML.
  - `Firebird` browser -> `mozilla:firebird` (never `firebirdsql:firebird`).
  - `Chrome Mobile` / `Chrome Mobile iOS` / `Chrome Webview` -> `google:chrome` with accurate `target_sw` (`android`, `iphone_os`) and `target_hw` (`x64`, `x86`, `arm`).

---

## Testing Architecture

The repository uses a **3-tier verification strategy**:

1. **Fast Default Suite (`mix test`):** Unit tests, runnable `iex>` doctests, `DeviceIdentifier.InvariantsTest` (deterministic fuzzing across malformed UAs, invalid UTF-8 bytes, and `Sec-CH-UA-*` / `NavigatorUAData` headers), regression tests (`test/regression_test.exs`), and core parser/bot/client-hints Matomo fixtures (`~4s`).
2. **Full Matomo Conformance (`mix test --include full_fixtures`):** Parallel verification across all ~39,000+ cases in `test/fixtures/fixtures/*.yml` (`DeviceIdentifier.FixtureSuites.FullFixturesTest`), executed automatically by `./scripts/check.sh`.
3. **Legacy Parity Check (`mix device_identifier.compare`):** Pre-release parity comparison across `priv/uainspector_examples.json` (with optional `--include-cpe`).

See `docs/TESTING.md` for full testing commands, database sync prerequisites, invariant coverage, and benchmark instructions.

---

## Contributing & Community

Contributions are welcome and appreciated. To keep quality and maintainability high:

- Start with a clear issue or PR description that explains problem, approach, and trade-offs.
- Keep changes focused and include tests for behavioral changes.
- Run all project quality gates before opening or updating a PR:
  - `mix format --check-formatted`
  - `mix test`
  - `mix credo --strict`
  - `mix dialyzer`
- Follow clean-room and licensing rules in [CONTRIBUTING.md](CONTRIBUTING.md), including never committing Matomo `regexes/` or fixture YAML files.

Please also read and follow our [Code of Conduct](CODE_OF_CONDUCT.md) to help keep the project welcoming and respectful for everyone.

---

## Acknowledgements

- **[Matomo](https://github.com/matomo-org) (`device-detector`):** Deep thanks to the Matomo team and contributors for years of curating and maintaining the comprehensive open-source YAML regex databases and conformance fixtures.
- **[Digital Onboarding](https://github.com/digitalonboarding) (`ua_inspector`):** Deep thanks to the maintainers and contributors of `ua_inspector` for pioneering Elixir User-Agent parsing and establishing the ergonomic public API that `DeviceIdentifier` preserves.
- **[@ream88](https://github.com/ream88):** Thanks for performance work in #1 (`Prefilter rules by required literals before regex matching` and `Add fixture-sample parse benchmark`) shipped in `v0.2.0`.

---

## License

All Elixir code in this repository is licensed under the **Apache License 2.0** (see [LICENSE](LICENSE)).

Matomo's YAML regex databases and test fixtures downloaded via `mix device_identifier.sync` and `mix device_identifier.sync_fixtures` are external data licensed by Matomo under **LGPL-3.0-or-later**; their `LICENSE` file is preserved inside the synced target directory.
