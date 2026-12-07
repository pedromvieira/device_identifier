# Testing Guide

`DeviceIdentifier` follows a **3-tier testing strategy** designed to keep local edit-compile-test cycles fast (~5 seconds) while still validating full conformance against Matomo's ~39,000+ upstream YAML fixtures and historical `ua_inspector` datasets before release.

---

## Prerequisites: Syncing External Databases & Fixtures

Because Matomo's regex YAML databases and official fixture files are external **LGPL-3.0-or-later** data (excluded from Git and Hex.pm), sync them once before running fixture tests:

```bash
# 1. Download Matomo YAML regex rules + LICENSE + METADATA.json into priv/regexes/
mix device_identifier.sync

# 2. Download Matomo official YAML test fixtures + LICENSE into test/fixtures/
mix device_identifier.sync_fixtures
```

---

## The 3-Tier Test Strategy

### Tier 1 — Fast Default Suite (`mix test`)

Runs automatically on every `mix test` invocation (typically **~5–6 seconds**):

```bash
mix test
```

Includes:
- **Unit tests & runnable `iex>` doctests** across all modules in `lib/` (`test/device_identifier/*_test.exs`, `test/device_identifier/parsers/*_test.exs`, `test/mix/tasks/*_test.exs`)
- **CPE 2.3 generator tests** (`test/device_identifier/cpe_test.exs`) verifying NVD-accurate WFN/compact formatting, escaping, result-aware OS/browser overrides, and `:unknown` preservation
- **Zero-dependency fuzz & invariant tests** (`test/device_identifier/invariants_test.exs`) exercising malformed UAs, long strings, null/control bytes, invalid UTF-8 binaries, and corrupted `Sec-CH-UA-*` / JS `NavigatorUAData` headers to assert:
  - Crash freedom (`parse/2`, `parse_client/2`, `CPE.from_result/2`)
  - No `nil` or `""` leakage into unresolved fields (strict `:unknown` sentinels)
  - Strict consistency across `bot?/1,2`, `desktop?/1,2`, `mobile?/1,2`, and `hbbtv?/1` (mutually exclusive predicates; bots are never desktop/mobile)
- **Curated regression suite** (`test/regression_test.exs`) locking down real-world cases promoted from legacy comparisons (`Tablet PC 2.0` desktop Windows, macOS Apple desktop, Chrome WebView, Samsung Galaxy, Outlook PIM, WhatsApp, Googlebot, and runtime database version metadata)
- **Core Matomo parser fixtures** (`@moduletag :fixtures`, 16 suites: `OSFixturesTest`, `BotFixturesTest`, `ClientFixturesTest`, `DeviceFixturesTest`, and `ClientHintsFixturesTest`)

`test/test_helper.exs` configures `ExUnit.start(exclude: [:full_fixtures])` so the ~39,000+ full conformance suite does not slow down everyday TDD loops.

---

### Tier 2 — Full Matomo Conformance (`--include full_fixtures`)

Validates all remaining ~80 YAML files under `test/fixtures/fixtures/*.yml` (~39,000+ total test cases across smartphones, tablets, phablets, TVs, smart displays, consoles, car browsers, cameras, feature phones, wearables, peripherals, media players, feed readers, and mobile apps):

```bash
# Run only the 80 sharded full-conformance files (~40s across CPU cores)
mix test --only full_fixtures

# Run everything (Tier 1 + Tier 2 combined)
mix test --include full_fixtures
```

`test/fixture_suites/full_fixtures_test.exs` shards files into 16 `async: true` ExUnit modules so BEAM cores execute all shards concurrently. This tier runs automatically in `./scripts/check.sh` and CI/release preflight checks.

---

### Tier 3 — Legacy `ua_inspector` Parity Check (`mix device_identifier.compare`)

Validates real-world behavior and opt-in NVD CPE output against saved `ua_inspector` snapshots (`priv/uainspector_examples.json` or `.jsonl`) prior to releases or Matomo database version bumps:

```bash
# Standard parity check + top diff signatures (writes tmp/compare_report.json)
mix device_identifier.compare priv/uainspector_examples.json

# Include opt-in NVD CPE 2.3 comparison against legacy cpe fields
mix device_identifier.compare priv/uainspector_examples.json --include-cpe

# Quick 25,000-entry sample or client-only comparison
mix device_identifier.compare priv/uainspector_examples.json --include-cpe --limit 25000
mix device_identifier.compare priv/uainspector_examples.json --mode client --output tmp/compare_client.json
```

Entries are classified into four buckets (`exact_match`, `resolution_upgrade`, `resolution_drop`, `value_mismatch`). When reviewing `resolution_drop` or unexpected `value_mismatch` entries in `tmp/compare_report.json`, promote confirmed bug fixes into `test/regression_test.exs` so they become permanent Tier 1 guards.

---

## Targeted Commands & Benchmarks

```bash
# Run a single test file
mix test test/device_identifier/cpe_test.exs
mix test test/device_identifier/invariants_test.exs

# Run only unit tests, doctests, invariants, and regressions (no YAML fixtures needed)
mix test --exclude fixtures --exclude full_fixtures

# Run only core parser/bot/OS/device/client-hints Matomo fixtures
mix test --only fixtures

# Run Benchee throughput and memory benchmarks
mix run bench/parse_bench.exs
```

---

## Verification Gate (Preflight Checklist)

Before committing changes or publishing a release, run `./scripts/check.sh`, which enforces the full quality gate:

1. `mix format --check-formatted`
2. `mix test --include full_fixtures`
3. `mix credo --strict`
4. `mix dialyzer`
5. `mix docs`
6. `mix hex.build --unpack` tarball audit (verifying zero `.yml`/`.yaml`/`.php`/`.json`/`.jsonl`/`.tar` or dev files enter the Hex package)

```bash
./scripts/check.sh
```
