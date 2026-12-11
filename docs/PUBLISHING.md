# Publishing `device_identifier` to Hex.pm & GitHub

Maintainer release guide for `pedromvieira/device_identifier` (`pedro@vieira.net`).

---

## 1. Git Setup

The repository is configured for GitHub remote `git@github.com:pedromvieira/device_identifier.git` with author `Pedro Vieira <pedro@vieira.net>`:

```bash
git status
git remote -v
```

---

## 2. Hex.pm Authentication (One-Time Setup)

Authenticate your local Hex CLI account before publishing:

```bash
mix hex.user auth
mix hex.user whoami
```

---

## 3. PR / Release Documentation Routine

Execute this routine for every PR and every release:

- [ ] Add/update a `CHANGELOG.md` entry under `## Unreleased` describing user-visible changes.
- [ ] For release PRs, move finalized items to a versioned section (`## vX.Y.Z (YYYY-MM-DD)`).
- [ ] Credit contributors in changelog/release notes and reference the PR number(s) (for this repo use `#<number>`).
- [ ] Keep contributor acknowledgements up to date in `README.md` when a release includes notable external contributions.
- [ ] Update user-facing version references where needed (examples/snippets/docs).
- [ ] Ensure PR description summarizes behavior changes, testing performed, and any migration notes.

---

## 4. Preflight Verification & Package Audit

Run `./scripts/check.sh` before every release:

```bash
./scripts/check.sh
```

This runs:
1. `mix format --check-formatted`
2. `mix test` (unit tests, doctests, regression tests, and Matomo YAML fixture suites)
3. `mix credo --strict`
4. `mix dialyzer`
5. `mix docs`
6. `mix hex.build --unpack` into a temporary directory, asserting that NO `.yml`/`.yaml`, `.php`, `.json`/`.jsonl`, `.tar`, `AGENTS.md`, `docs/`, `scripts/`, `bench/`, `test/`, `tmp/`, `config/`, or `mix.lock` files are included in the Hex tarball.

---

## 5. Dry-Run & Publish to Hex.pm

1. **Dry-run build** (runs `./scripts/check.sh` and builds the `.tar` package without uploading):

   ```bash
   ./scripts/publish_hex.sh --dry-run
   ```

2. **Commit & push to GitHub**:

   ```bash
   git add -A
   git commit -m "Release v0.1.0"
   git push -u origin main
   ```

3. **Publish to Hex.pm**:

   ```bash
   ./scripts/publish_hex.sh
   ```

4. **Tag and push the release**:

   ```bash
   git tag -a v0.1.0 -m "Release v0.1.0"
   git push origin --tags
   ```

---

## 6. Git & Hex Exclusion Rules

Hex packages do not use `.hexignore`; instead, `mix.exs` controls package contents via `package[:files]` (strict whitelist) and `package[:exclude_patterns]` (defense-in-depth).

| Path / Pattern | Excluded from Git (`.gitignore`) | Excluded from Hex.pm (`mix.exs`) | Reason |
| --- | --- | --- | --- |
| `priv/regexes/` (`*.yml`, `LICENSE`, `METADATA.json`) | Yes | Yes | Matomo LGPL-3.0 external database synced via `mix device_identifier.sync` |
| `priv/uainspector_examples.json`, `priv/*.json`, `priv/*.jsonl` | Yes | Yes | Local benchmark/comparison snapshot data (94 MB) |
| `test/fixtures/`, `test/snapshots/` | Yes | Yes | External Matomo YAML test fixtures & snapshots |
| `tmp/`, `_build/`, `deps/`, `doc/`, `cover/` | Yes | Yes | Build artifacts, comparison outputs, generated docs |
| `/*.tar`, `/*.tar.gz`, `*.ez`, `*.beam`, `*.plt*` | Yes | Yes | Local Hex tarballs and Erlang/Dialyzer build files |
| `AGENTS.md`, `docs/`, `scripts/`, `bench/`, `test/`, `config/`, `mix.lock` | Tracked in Git | Yes (`package[:files]` whitelist) | Repo/dev tooling not needed by downstream Hex library consumers |
| `lib/`, `priv/.gitkeep`, `.formatter.exs`, `mix.exs`, `README.md`, `LICENSE`, `CHANGELOG.md` | Tracked in Git | Included | Clean Apache 2.0 Hex package payload |
