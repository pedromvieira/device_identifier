# Changelog

All notable changes to this project will be documented in this file.

## Unreleased

## v0.2.0 (2026-12-11)

### Changed

- `parse/2` is about 10-20x faster (fixture sample mean 10.7 ms -> 0.93 ms). A literal prefilter (`DeviceIdentifier.RuleIndex`) derives from each rule the text every match must contain, scans the User-Agent once, and runs only the regexes that can match, in the original rule order. Results are unchanged. Non-ASCII User-Agents take the full scan.
- The compiled database has a `:rule_index` key and device brands have a `:models_index` key; the `mobiles_chunks` key is gone.

### Added

- `bench/fixtures_bench.exs`: per-parse timings over a deterministic sample of the Matomo fixtures.

### Credits

- Thanks to [@ream88](https://github.com/ream88) for contribution in #1:
  - `Prefilter rules by required literals before regex matching`
  - `Add fixture-sample parse benchmark`

## v0.1.0 (2026-12-07)

### Added

- Clean-room Apache 2.0 Elixir User-Agent and Client Hints parser with drop-in `UAInspector` API parity (`DeviceIdentifier`).
- Runtime/build-time Matomo regex database downloader (`DeviceIdentifier.Sync` and `mix device_identifier.sync`) with strict path-traversal protection, upstream `LICENSE` preservation, and `METADATA.json` version tracking.
- Test fixture downloader (`mix device_identifier.sync_fixtures`) using GitHub Git Trees + raw YAML downloads.
- Zero-copy `:persistent_term` store (`DeviceIdentifier.Store`) with isolated-process atomic `reload/0`, `ready?/0`, `database_version/0`, and `database_info/0`.
- Pure stateless parsers (`DeviceIdentifier.Parsers.Bot`, `OS`, `Client`, `Device`) and `DeviceIdentifier.ClientHints`.
- Bulk legacy `ua_inspector` snapshot comparison (`DeviceIdentifier.Compare` and `mix device_identifier.compare`).
