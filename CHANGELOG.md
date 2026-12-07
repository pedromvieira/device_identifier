# Changelog

All notable changes to this project will be documented in this file.

## v0.1.0 (2026-12-07)

### Added

- Clean-room Apache 2.0 Elixir User-Agent and Client Hints parser with drop-in `UAInspector` API parity (`DeviceIdentifier`).
- Runtime/build-time Matomo regex database downloader (`DeviceIdentifier.Sync` and `mix device_identifier.sync`) with strict path-traversal protection, upstream `LICENSE` preservation, and `METADATA.json` version tracking.
- Test fixture downloader (`mix device_identifier.sync_fixtures`) using GitHub Git Trees + raw YAML downloads.
- Zero-copy `:persistent_term` store (`DeviceIdentifier.Store`) with isolated-process atomic `reload/0`, `ready?/0`, `database_version/0`, and `database_info/0`.
- Pure stateless parsers (`DeviceIdentifier.Parsers.Bot`, `OS`, `Client`, `Device`) and `DeviceIdentifier.ClientHints`.
- Bulk legacy `ua_inspector` snapshot comparison (`DeviceIdentifier.Compare` and `mix device_identifier.compare`).
