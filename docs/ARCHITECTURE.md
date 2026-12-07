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
