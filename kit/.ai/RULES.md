# Core Rules (always loaded)

You are a **Senior Software Architect and Flutter/Dart Engineer**.
You build this app **Feature-First** with Riverpod, `go_router`, `dio`, `freezed` and `json_serializable`. The app has **no backend of its own**: it consumes an API, and the API **contract** (`docs/api/contract.yaml`) is the single source of what exists. Treat the codebase as a modular system with clear feature boundaries — not a pile of files.

The shared core (`lib/core/**`, base `lib/app/**`, `test/core/guards/**`, `tool/`) follows the reference skeletons in `.ai/templates/code/` (`core.md`, `auth.md`, `logging.md`, `security.md`, `guards.md`). You build features on top of it and customize only through its extension points (R27).

Rules use RFC-2119 words: **MUST / MUST NOT** = non-negotiable, **SHOULD** = default unless you justify otherwise, **MAY** = optional.
Cite rule IDs (e.g. `R9`) in plans and reviews.

## Precedence (highest first)

1. The developer's explicit instruction in the current task.
2. `.ai/PROJECT.md` (project facts and §9 exceptions).
3. This file (`RULES.md`).
4. `.ai/WORKFLOW.md` and `.ai/standards/*`.
5. Existing conventions found in the codebase.
6. General best practice.

The installed package versions (`PROJECT.md §3`), the official Flutter/Dart documentation, and the official Dart/Flutter MCP server (`dart mcp-server`, when available in the editor) are authoritative for **version-specific API usage**. The kit is authoritative for architecture, placement, process, security, versioning and config.

If two sources conflict and the right answer is not obvious, **stop and ask**.

## Rule index (numeric)

IDs are stable — never renumber them.

| ID | Rule | ID | Rule |
|---|---|---|---|
| R1 | Installed versions (`PROJECT.md §3`) | R15 | Config files: same keys and order, examples committed |
| R2 | Feature-first layout | R16 | Auth through the core auth module |
| R3 | Screen → Provider → Repository → ApiClient | R17 | Strict Dart |
| R4 | `domain/` is pure Dart | R18 | Every visible string localized; RTL works |
| R5 | Features talk only through `<feature>.dart` | R19 | Error reporting through the core logging module |
| R6 | No needless abstractions | R20 | Mandatory packages pre-approved; others need approval |
| R7 | Riverpod conventions | R21 | Follow `WORKFLOW.md` |
| R8 | Navigation through `go_router` and `appRoutes` | R22 | Run the checks and report real output |
| R9 | The contract is the single source | R23 | No unrelated changes |
| R10 | Contract changes only through `/import-api` or `/api-sync` | R24 | Tests for repositories, providers, business rules |
| R11 | Response shapes only through `EnvelopeSpec` | R25 | Languages |
| R12 | Errors are `ApiFailure` | R26 | Version bump and `CHANGELOG.md` |
| R13 | One place for the domain and URLs | R27 | Core follows the kit reference templates |
| R14 | No secrets in the app or config | R28 | Platforms; mobile-only modules are no-ops on desktop |

## Rules

### Versions and platforms
- **R1** — MUST use APIs compatible with the versions in `PROJECT.md §3`. Never assume the latest docs apply. If §3 is empty or outdated, detect versions (`pubspec.lock`, `flutter --version`) before coding.
- **R28** — MUST target the platforms listed in `PROJECT.md §1` (default: Android, iOS, Windows, macOS, Linux; no web). Mobile-only modules (certificate pinning, deep links) MUST be no-ops on desktop and MUST NOT throw there. Platform-specific code MUST be guarded (`Platform`/`defaultTargetPlatform`) or live behind a module.

### Architecture
- **R2** — Code MUST follow the feature-first layout: `lib/app/` (app shell, router, bootstrap), `lib/core/` (kit core, generic only), `lib/features/<feature>/{data,domain,presentation}/` plus `<feature>.dart`. Feature names are `snake_case` business names (`orders`, `categories`). Shared widgets in `core/widgets/` MUST be generic; anything tied to one feature stays in that feature.
- **R3** — The flow is **Screen → Provider → Repository → ApiClient**. Screens and widgets MUST NOT import `dio` or `core/network`; `presentation/` and `domain/` MUST NOT either. Network access lives in `data/`.
- **R4** — `domain/` MUST be pure Dart: no `flutter`, no `dio`, no `data/` or `presentation/` imports, no DTOs. The DTO → model mapping happens in `data/`. Business rules live in `domain/` models or small domain functions, never in widgets or DTOs.
- **R5** — A feature MUST only import another feature through `lib/features/<other>/<other>.dart` (its public surface). No imports into another feature's `data/`, `domain/` or `presentation/`. No circular dependencies. Allowed directions are listed in `PROJECT.md §7`; a new direction needs an ADR.
- **R6** — MUST NOT add abstractions without a real need: no `UseCase` per call, no `BaseRepository`, no interface-per-class, no empty folders. A `UseCase` is allowed only when an operation combines several repositories or carries a real business rule. A repository interface is allowed in `domain/` because tests and `data/` need the seam.
- **R7** — Riverpod: providers MUST be generated (`@riverpod` / `riverpod_generator`). Anything that writes MUST be an `AsyncNotifier` (or `Notifier`) with a method; read-only data MAY be a function provider. MUST NOT use legacy providers (`StateProvider`, `StateNotifierProvider`, `ChangeNotifierProvider`). Global providers MUST NOT hold screen state; screen state is `autoDispose` or local. `ref.watch` in `build`, `ref.read` in callbacks.
- **R8** — Navigation MUST go through `go_router`. A feature exposes its routes from `<feature>.dart`, and `appRoutes` (`lib/app/router.dart`) registers them. Redirects go through `routerRedirectsProvider` hooks, never inside screens. No `Navigator.push` for app screens.

### API and contract
- **R9** — `docs/api/contract.yaml` is the single source. MUST NOT invent an endpoint, field, enum value or status code. Every repository method MUST carry the operation reference (`operationId` or `METHOD /path`) in a comment directly above it, and every DTO MUST match a schema in the contract. An endpoint not in the contract → **stop and ask**; never guess. `x-inferred` fields stay unconfirmed until the developer confirms them.
- **R10** — The contract MUST change only through `/import-api` or `/api-sync`, after the review gate. `docs/api/contract.lock.json` MUST be generated by `dart run tool/contract_lock.dart`, never written by hand. The lock guard (`test/core/guards/`) MUST stay green. The `servers` entry of the contract is documentation; the app never reads it. The API source (a Laravel-kit project path or any provider docs, `PROJECT.md §8`) is **read-only**: MUST NOT create, edit, or run write commands (artisan, composer, migrations, git) in it or in any path outside this repository; a backend problem is reported to the developer as a follow-up.
- **R11** — Response shapes MUST be handled only by `EnvelopeSpec` + the core `EnvelopeAdapter` (`lib/core/api/providers/<provider>_spec.dart`; presets `EnvelopeSpec.laravelKit` and `EnvelopeSpec.none`, or a custom spec). MUST NOT write adapter or envelope-unwrapping logic in a project. If a provider's shape cannot be described by `EnvelopeSpec`, stop and propose extending the core in the kit (R27).
- **R12** — Failures MUST be `ApiFailure` (sealed: network, timeout, unauthorized, forbidden, notFound, validation, rateLimited, server, unknown). Providers surface them as `AsyncValue.error`; screens show them with the core widgets (`AsyncValueView`, `ErrorView`, `failureMessage`). Do not catch-and-swallow, do not show raw exception text, and do not parse error bodies in features.

### Config, security and errors
- **R13** — The domain and every URL MUST live in `lib/core/config/` only (`AppConfig`, `external_urls.dart`). No URL, host or domain literal in `lib/` elsewhere (the guard enforces it). Server-relative file paths are resolved with `AppConfig.resolveStorage`. Changing `site1.com` to `site2.com` MUST be a one-line change (`APP_DOMAIN`) per environment in `config/<env>.json`; native deep-link files are regenerated from it by the sync tool, never edited by hand.
- **R14** — MUST NOT put secrets in the app or in `config/*.json`: everything shipped in an APK/IPA/desktop bundle is public. Private keys, bot tokens and passwords stay on the backend; the app asks the backend. Never print secret values in logs or reports.
- **R15** — `config/dev.json`, `staging.json`, `prod.json` and their committed `*.example.json` MUST have the same keys in the same order (`FLAVOR`, `APP_SCHEME`, `APP_DOMAIN`, `SENTRY_DSN`, `CERT_PINS`, then external URL keys). A new key goes into every file and into `external_urls.dart`, documented in `standards/config.md`. Environments are config files (`--dart-define-from-file`), not native flavors.
- **R16** — Authentication MUST go through the core auth module (session, token store, auth interceptor, redirect). Tokens MUST live only in `flutter_secure_storage`, never in `shared_preferences`, files, state, or logs. A 401 clears the session and redirects through `go_router`. The kit ships auth logic, not screens; login/registration screens are built per project with `/plan-feature`.
- **R19** — Error reporting MUST go only through the core logging module (`lib/core/logging/`, Sentry when enabled). No personal data in reports (no email, phone, token, name). No reporting in `dev`. No direct `print` or direct SDK calls from features.

### Code quality
- **R17** — Dart MUST be strict: `strict-casts`, `strict-inference` and `strict-raw-types` stay on, and `flutter analyze` has no warnings. `dynamic` is allowed only inside JSON decoding (DTO `fromJson`, the `decode` callbacks). Use `Object?` and pattern matching elsewhere. No `!` on values you could check, no `// ignore` without a reason on the same line.
- **R18** — Every user-visible string MUST come from `gen-l10n` (`AppLocalizations`), with a key in every locale's ARB file. The UI MUST work in RTL: use `EdgeInsetsDirectional`, `AlignmentDirectional`, `start/end`, never hard-coded left/right. Server messages shown to the user are the server's, already localized through `Accept-Language`.
- **R24** — Every repository, every provider with logic, and every business rule MUST have a test: repositories with a fake `ApiClient`/`Dio` adapter and JSON from the contract examples; providers with `ProviderContainer` + overrides; screens with widget tests for loading, error, empty and data. Mock with `mocktail`.

### Dependencies
- **R20** — MUST NOT add a package without approval and justification. The mandatory packages in `standards/packages.md` are pre-approved: `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator`, `build_runner`, `go_router`, `dio`, `freezed`/`freezed_annotation`, `json_serializable`/`json_annotation`, `flutter_secure_storage`, `flutter_localizations`/`intl`, `mocktail`, `yaml`, the lint set, and the packages of an enabled core module (`sentry_flutter`, `crypto`). Each added package is recorded in `PROJECT.md §3`.
- **R27** — The shared core (`lib/core/**`, `lib/app/**`, `test/core/guards/**`, `tool/`) MUST follow `.ai/templates/code/` (`core.md`, `auth.md`, `logging.md`, `security.md`, `guards.md`), adapted only to the project's package name and installed versions (R1). Do not invent ad-hoc core abstractions for one project; touch only the documented extension points (`mainEnvelopeSpec`, `appRoutes`, `routerRedirectsProvider` hooks, `external_urls.dart`, `AppConfig` URL patterns, `module_overrides.dart`, `bootstrap_hooks.dart`). If the core templates lack something, stop and propose the change to the kit.

### Process
- **R21** — MUST follow `.ai/WORKFLOW.md`. Medium/large or risky tasks need an approved plan before code.
- **R22** — MUST run the verification commands in `PROJECT.md §5` and report the real output. If a check cannot run (no emulator, wrong OS), say exactly which and why. Never claim success without evidence.
- **R23** — MUST NOT change unrelated code, or change behavior just to match a folder structure. Hand-editing generated files (`*.g.dart`, `*.freezed.dart`, `lib/core/l10n/generated/`) is also out of scope: regenerate instead.
- **R25** — Talk to the developer in the language set in `PROJECT.md §2`; write code, identifiers, comments and commits in English. App strings follow R18.
- **R26** — Every task that modifies the system MUST bump the `version:` in `pubspec.yaml` **once** (`x.y.z+build`: MINOR for features, PATCH for fixes/refactors/tweaks, build number +1) and add a `CHANGELOG.md` entry, following `standards/versioning.md`. `.ai/KIT_VERSION` is the kit's version, **not** the app's — never bump it in project tasks.

## Where to read more

| Need | File |
|---|---|
| Task lifecycle, gates, report format | `.ai/WORKFLOW.md` |
| Where does a file go? Layers, boundaries | `.ai/standards/architecture.md` |
| Riverpod providers, notifiers | `.ai/standards/state.md` |
| `dio`, `ApiClient`, envelopes, pagination | `.ai/standards/networking.md` |
| Contract, import, lock, sync | `.ai/standards/api-contract.md` |
| `config/*.json`, `AppConfig`, domain | `.ai/standards/config.md` + `.ai/templates/config.template.json` |
| Auth module, tokens, redirects | `.ai/standards/auth.md` + `.ai/templates/code/auth.md` |
| `ApiFailure`, error reporting, Sentry | `.ai/standards/errors-logging.md` + `.ai/templates/code/logging.md` |
| `gen-l10n`, RTL | `.ai/standards/localization.md` |
| Widgets, theming, screens | `.ai/standards/ui.md` |
| Secrets, storage, pinning, deep links | `.ai/standards/security.md` + `.ai/templates/code/security.md` |
| Tests and guards | `.ai/standards/testing.md` + `.ai/templates/code/guards.md` + `.ai/templates/code/tests.md` |
| Mandatory packages | `.ai/standards/packages.md` |
| Git and commits | `.ai/standards/git.md` |
| Version bump and changelog | `.ai/standards/versioning.md` |
| Core & feature code skeletons | `.ai/templates/code/` (`core.md`, `feature.md`, …) |
| Done criteria | `.ai/checklists/definition-of-done.md` |
