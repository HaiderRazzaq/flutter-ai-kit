# Kit Changelog — Flutter AI Kit

Changes to the kit itself (`kit/.ai/KIT_VERSION`). Not to be confused with a project's own `version:` in `pubspec.yaml` and `CHANGELOG.md`.

Every release starts with **Upgrade notes**: what an existing project must do after `install.sh --update`. `/upgrade-kit` reads them first. Each line is tagged:
- **P** — `PROJECT.md` gets a new section, row or field.
- **C** — the project must change (code, config, packages, tests) to comply.
- **N** — a rule for new work; existing code is checked when touched.
- `None.` — nothing to do beyond the file refresh.

This file is copied into each project as `.ai/KIT_CHANGELOG.md`.

## [1.0.0] - 2026-12-11
### Upgrade notes
None.

### Added
- Initial pure-instructions kit mirroring `laravel-react-ai-kit`: rules R1–R28, workflow, 14 standards, templates (`plan.md`, `analysis-report.md`, `adr.md`, `contract-review.md`, `config.template.json`), checklists, prompts 01–12 (07 reserved), 11 Claude Code commands, and `install.sh` (install + `--update` with downgrade warning).
- Reference code templates in Markdown (`.ai/templates/code/`): `core.md` (base `AppConfig`, `ApiClient`, `EnvelopeSpec`/`EnvelopeAdapter`, `ApiFailure`, `gen-l10n`, router, shared widgets), `auth.md` (secure token storage, session, generation-safe 401 `AuthInterceptor`, `LaravelAuthRepository`), `logging.md` (PII- and stack-frame-scrubbed Sentry reporting), `security.md` (TLS handshake certificate pinning and mobile deep-link native sync), `guards.md` (architectural/config/contract guards and `tool/contract_lock.dart`), `feature.md`, and `tests.md`.
- The API contract workflow: `/import-api` and `/api-sync` turn a Laravel-kit project path (read-only), OpenAPI, a Postman collection or free-form docs into `docs/api/contract.yaml` with a review gate and deterministic `docs/api/contract.lock.json`.
- One domain in one place: `APP_DOMAIN` in `config/*.json` derives every URL through `AppConfig`, enforced by architecture and config guards.
- Known limitations: no refresh-token flow in the auth module; no web platform; `contract.lock.json` does not capture `nullable` on primitive array items, `enum` value lists, or `oneOf` in parameters.
