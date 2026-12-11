# Contributing to DeviceIdentifier

Thank you for helping improve `device_identifier`.

## Before You Start

- Search existing issues/PRs to avoid duplicate work.
- For larger changes, open an issue first to align on scope and approach.
- Keep PRs focused and easy to review.

## Development Expectations

- Preserve API and behavior parity goals with `UAInspector` unless a change is intentionally documented.
- Add or update tests for behavior changes.
- Keep parser modules pure and stateless, with compiled data coming from `DeviceIdentifier.Store`.
- Use `:unknown` (not `nil`) for unresolved fields in public result structures.

## Required Checks

Run these commands before opening or updating a PR:

```bash
mix format --check-formatted
mix test
mix credo --strict
mix dialyzer
```

## Clean-Room and Licensing Rules

- Do not read, inspect, or translate Matomo PHP source code.
- Use only Matomo YAML regex schemas and official YAML fixtures as external behavior sources.
- Never commit Matomo `regexes/` or `test/fixtures/` YAML files to git.
- Preserve Matomo's `LICENSE` file when syncing external database files.

## Pull Request Checklist

- Clear problem statement and rationale in the PR description.
- Tests and docs updated for user-visible changes.
- Changelog entry added for notable changes.
- All required checks passing.

## Community

Please follow our [Code of Conduct](CODE_OF_CONDUCT.md) in all project spaces.
