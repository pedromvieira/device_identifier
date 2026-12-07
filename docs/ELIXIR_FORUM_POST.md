# Introducing DeviceIdentifier v0.1.0 — A Modern, Zero-Dependency-Hell Drop-In Replacement for UAInspector

Hi everyone! 👋

I’m happy to share **[`device_identifier`](https://hex.pm/packages/device_identifier)** (`v0.1.0`), a modern, **Apache 2.0–licensed** Elixir User-Agent and HTTP/JS Client Hints parser designed as a drop-in replacement for `UAInspector`.

* **Hex.pm:** https://hex.pm/packages/device_identifier
* **HexDocs:** https://hexdocs.pm/device_identifier
* **GitHub:** https://github.com/pedromvieira/device_identifier

---

## Why I Built It (and Full Transparency on Using AI)

I needed Matomo `device-detector` User-Agent and Client Hints parsing on modern Elixir/OTP without dragging in legacy transitive dependencies or wrestling with old dependency chains in a project whose maintenance status felt uncertain. Rather than spending weeks untangling old dependencies or maintaining fragile forks, I wanted a clean, minimal, modern Elixir implementation from scratch.

I also want to be **100% transparent**: **this library was built with AI coding assistance** specifically to avoid legacy dependency hell while targeting Elixir `~> 1.18` and modern OTP primitives.

Because transparency alone isn't enough when AI is involved, I held the codebase to strict verification standards:

* **Strictly clean-room:** Zero PHP code was ever inspected or translated. All parsing behavior was derived strictly from Matomo's external YAML regex schemas and official YAML test fixtures.
* **Verified at scale:** Tested against Matomo's full official YAML test suite (`~39,000+` fixture cases across core parser tests, bots, OSes, browsers, devices, Client Hints, and 80 sharded device/app conformance files), deterministic fuzz/invariant tests (invalid UTF-8, control bytes, malformed headers, `:unknown` sentinel guarantees, mutually exclusive predicates), **`mix credo --strict`** (0 issues), and **Dialyzer** (0 errors).
* **Validated on real-world production data:** Diffed against **109,557** historical `ua_inspector` User-Agent records before release.

---

## What Makes It Modern & Minimal?

* **1 Runtime Dependency Only:** `yaml_elixir` (`~> 2.11`) is the *only* runtime dependency. Networking, TLS certificate verification, tarball extraction, regex compilation, JSON decoding, and storage all use built-in OTP/Elixir (`:httpc`, `:ssl`, `:public_key`, `:erl_tar`, `:zlib`, `:re`, `:persistent_term`, and built-in `JSON`).
* **Zero-Copy Concurrent Reads:** No Poolboy worker pools or GenServer bottlenecks. Regexes are compiled into `:re.mp()` terms stored in `:persistent_term` (`DeviceIdentifier.Store`) for lock-free concurrent reads across every BEAM process.
* **Isolated Atomic Reloads & Runtime Version Visibility:** `DeviceIdentifier.reload/0` compiles updated YAML rules inside a short-lived isolated process (reclaiming temporary YAML AST memory immediately on exit) and swaps the `:persistent_term` key atomically. You can inspect `DeviceIdentifier.database_version/0` (e.g. `"6.5.0"`) and `DeviceIdentifier.database_info/0` at runtime.
* **Drop-In `UAInspector` API Parity:**
  * `parse/1,2`, `parse_client/1,2`, `bot?/1,2`, `desktop?/1,2`, `mobile?/1,2`, `hbbtv?/1`, `ready?/0`, `reload/0`
  * Same `:unknown` sentinel convention (never `nil`) and case-insensitive Plug/Conn headers (`Sec-CH-UA-*`, `X-Requested-With`) plus JS `NavigatorUAData` camelCase maps.
* **Clean Apache 2.0 + External Data Separation:** No Matomo LGPL YAML files or fixtures live in Git or the Hex package. `mix device_identifier.sync` downloads only `regexes/**/*.yml`, preserves Matomo's `LICENSE`, and records version metadata in `METADATA.json`.
* **Opt-In Pure NVD CPE 2.3 Support (`DeviceIdentifier.CPE`):** Keeps `%DeviceIdentifier.Result{}` completely untouched for `UAInspector` parity while providing `DeviceIdentifier.CPE.from_result/2` to generate curated, NVD-accurate CPE 2.3 WFN or `:compact` strings (fixing legacy pitfalls like `Mac < 11` vs `>= 11`, `microsoft:windows_` trailing underscores, `Edge` vs `Edge Chromium`, and `Mozilla Firebird` vs `firebirdsql`), returning `:unknown` for unmapped entries instead of guessing.
* **Built-In Legacy Parity Diff Tool:** `mix device_identifier.compare` (with optional `--include-cpe`) compares your existing `ua_inspector` JSON/JSONL snapshots concurrently across cores.

---

## Quick Start

Add `:device_identifier` to `mix.exs`:

```elixir
def deps do
  [
    {:device_identifier, "~> 0.1.0"}
  ]
end
```

Download the Matomo YAML regex database (`6.5.0` by default):

```bash
mix deps.get
mix device_identifier.sync
```

Parse User-Agents and Client Hints:

```elixir
result =
  DeviceIdentifier.parse(
    "Mozilla/5.0 (Macintosh; Intel Mac OS X 14_4_1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0.0.0 Safari/537.36",
    [{"sec-ch-ua-platform", ~s("macOS")}, {"sec-ch-ua-arch", ~s("arm")}]
  )

result.os
#=> %DeviceIdentifier.Result.OS{name: "Mac", version: "14.4.1", platform: "ARM"}

result.client
#=> %DeviceIdentifier.Result.Client{type: "browser", name: "Chrome", version: "124.0.0.0", engine: "Blink", engine_version: "124.0.0.0"}

DeviceIdentifier.database_version()
#=> "6.5.0"

# Opt-in NVD CPE 2.3 identifiers:
%{os: os_cpe, client: client_cpe} = DeviceIdentifier.CPE.from_result(result)
os_cpe.cpe
#=> "cpe:2.3:o:apple:macos:14.4.1:*:*:*:*:*:arm:*"
```

---

## Big Thank You

None of this would exist without the incredible open-source work of two communities:

* **https://github.com/matomo-org** (`device-detector`) — Thank you to the Matomo team and every contributor who has maintained the comprehensive YAML regex databases and test suites over the years.
* **https://github.com/digitalonboarding** (and all `ua_inspector` contributors) — Thank you for years of pioneering Elixir support, thoughtful API ergonomics, and inspiration that made drop-in parity possible.

---

## Try It Out & Share Feedback!

If you are currently using `ua_inspector` or need fast User-Agent + Client Hints + CPE parsing in Elixir, please give `device_identifier` a spin:

* Run `mix device_identifier.compare path/to/your_examples.json` against your own traffic samples to see how it compares.
* Open issues, share tricky User-Agent edge cases, or contribute PRs at https://github.com/pedromvieira/device_identifier.

I’d love to hear your feedback!
