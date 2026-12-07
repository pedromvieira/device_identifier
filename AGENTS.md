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
