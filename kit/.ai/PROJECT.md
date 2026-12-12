# Project Profile

> ✏️ **This is the ONLY kit file you must edit per project.**
> Everything else in `.ai/` is shared across projects (kit-owned).
>
> - Fields marked **[AUTO]** can be filled by the AI: run `/setup-project`, `/reconcile-kit` or `/analyze` (Claude Code) or the matching prompt in `.ai/prompts/`.
> - Fields marked **[YOU]** need a human decision.
> - When a value here conflicts with a kit standard, **this file wins** for this project (see §9).

---

## 1. Identity [YOU]

- **Name (display):** `<App Name>`
- **Dart package name (`pubspec.yaml` → `name`):** `<package_name>`
- **Application id / bundle id:** `<com.example.app>`
- **Business domain (2–3 lines):** `<what the app does and for whom>`
- **User roles:** `<e.g. customer, courier, admin>`
- **Status:** `new project | existing project | in architecture migration`
- **Platforms (R28):** `android` `ios` `windows` `macos` `linux` — **web: no** (`web/` removed with the developer's approval)
- **Base:** `flutter create` project + kit core architecture (`.ai/templates/code/core.md`), Feature-First

## 2. Communication [YOU]

- **Language for talking with the developer:** Arabic
- **Language for code, identifiers, comments, commits, docs in code:** English
- **UI languages (`gen-l10n`):** `ar` `en` (default locale: `ar | en`) — **RTL required:** `yes | no`

## 3. Stack versions [AUTO]

> Re-check only when `pubspec.lock` changes. Last checked: `YYYY-MM-DD`
> The kit pins no versions: the real project values win and are recorded here (R1).

| Technology | Version | Source |
|---|---|---|
| Flutter | `?` | `flutter --version` |
| Dart | `?` | `flutter --version` / `pubspec.yaml` → `environment.sdk` |
| flutter_riverpod / riverpod_annotation / riverpod_generator | `?` | `pubspec.lock` |
| go_router | `?` | `pubspec.lock` |
| dio | `?` | `pubspec.lock` |
| freezed / freezed_annotation | `?` | `pubspec.lock` |
| json_serializable / json_annotation | `?` | `pubspec.lock` |
| build_runner | `?` | `pubspec.lock` |
| flutter_secure_storage | `?` (auth module) | `pubspec.lock` |
| flutter_localizations / intl | `?` | `pubspec.lock` |
| mocktail | `?` | `pubspec.lock` |
| yaml (contract lock tool) | `?` | `pubspec.lock` |
| sentry_flutter | `?` (only when Sentry is enabled) | `pubspec.lock` |
| crypto | `?` (only when pinning is enabled) | `pubspec.lock` |
| Lint set (`flutter_lints` or other) | `?` | `pubspec.lock` + `analysis_options.yaml` |
| Other approved packages (R20) | `<name version — why — ADR>` | `pubspec.lock` |

## 4. Detected conventions [AUTO → confirm]

| Convention | Value | Notes |
|---|---|---|
| State management | **Riverpod** with `riverpod_generator` | `@riverpod`; `AsyncNotifier` for writes (R7) |
| Routing | **go_router** | Routes registered in `appRoutes` (`lib/app/router.dart`) (R8) |
| HTTP | **dio** behind `ApiClient` | Presentation and domain never import it (R3) |
| Models | **freezed** (domain) + **json_serializable** (DTOs) | |
| Config files | `config/{dev,staging,prod}.json` + `*.example.json` | Passed with `--dart-define-from-file`; same keys, same order (R15) |
| Analysis | strict-casts, strict-inference, strict-raw-types | R17 |
| File naming | `snake_case.dart` | Feature folders `snake_case` |
| Localization | `gen-l10n`, ARB files in `lib/core/l10n/arb/` | R18 |
| Tests mirror `lib/` | `test/features/<f>/...` + `test/core/guards/` | R24 |
| Generated files | `*.g.dart`, `*.freezed.dart`, `lib/core/l10n/generated/` | Never edited by hand (R23) |

### URL patterns (single place: `lib/core/config/app_config.dart`) (R13)

> Mirrors the constants in `AppConfig`. Changing a pattern means editing that file **and** this table. `{scheme}` and `{domain}` come from `APP_SCHEME` / `APP_DOMAIN` in `config/<env>.json`.

| Name | `AppConfig` constant | Pattern | Example (`https` + `site1.com`) |
|---|---|---|---|
| `website` | `websiteUrlPattern` | `{scheme}://{domain}` | `https://site1.com` |
| `api` | `apiUrlPattern` | `{scheme}://{domain}/api` | `https://site1.com/api` |
| `storage` | `storageUrlPattern` | `{scheme}://{domain}/storage` | `https://site1.com/storage` |

- External providers have their own full-URL key in `config/*.json` (read through `external_urls.dart`), e.g. `PAYMENT_API_URL`: `<none | keys>`.

## 5. Commands [AUTO → confirm]

> Kit defaults shown. Confirm against `pubspec.yaml` and the project's scripts. Verification runs in the order of `WORKFLOW.md` Phase 4.

| Purpose | Command |
|---|---|
| Format check | `dart format --output=none --set-exit-if-changed lib test tool` |
| Code generation | `dart run build_runner build --delete-conflicting-outputs` |
| Localization | `flutter gen-l10n` |
| Static analysis | `flutter analyze` |
| Tests (all) | `flutter test` |
| One test | `flutter test <path>` |
| Guards only | `flutter test test/core/guards` |
| Contract lock (write) | `dart run tool/contract_lock.dart` |
| Contract check | `dart run tool/contract_lock.dart --check` |
| Contract diff | `dart run tool/contract_lock.dart --diff` |
| Run (dev) | `flutter run --dart-define-from-file=config/dev.json` |
| Build Android (debug) | `flutter build apk --debug --dart-define-from-file=config/dev.json` |
| Build desktop (debug) | `flutter build <windows\|macos\|linux> --debug --dart-define-from-file=config/dev.json` |
| Native config sync (deep links only) | `dart run tool/sync_native_config.dart --config config/prod.json` |

## 6. Features [AUTO → YOU confirm]

| Feature | Folder | Contract operations used | Routes | Status |
|---|---|---|---|---|
| `<feature>` | `lib/features/<feature>` | `<operationId, …>` | `<paths>` | `planned \| in progress \| done` |

## 7. Allowed feature dependencies [YOU]

> Direction is one-way, through `<feature>.dart` only (R5). Anything not listed is **not allowed** without an ADR.

```
orders   → products   (reads Product via products.dart)
orders   → cart       (reads the current cart via cart.dart)
cart     → products   (reads Product via products.dart)
```

## 8. Module toggles [YOU]

| Module | State | Notes |
|---|---|---|
| **API source** | `laravel-kit project at <path> \| provider <name>` | `laravel-kit`: the Laravel project is read-only input for `/import-api` (routes, Form Requests, API Resources); nothing is written there. Provider: the docs format imported (`OpenAPI \| Postman \| free-form`). Contract: `docs/api/contract.yaml`. |
| **Auth module** | `ENABLED \| DISABLED` | Session, token store (`flutter_secure_storage`), interceptor, 401 redirect, auth repository (R16). Logic only — screens are built per project. Auth style: `laravel-kit (/api/v1/auth/*) \| custom (refresh token: yes \| no)`. |
| **Sentry** | `ENABLED \| DISABLED` | `sentry_flutter`, DSN in `config/*.json` (`SENTRY_DSN`), no personal data, off in `dev` unless asked (R19). Alternative (Crashlytics): record under §9 + ADR. |
| **Deep links** | `ENABLED \| DISABLED` | Mobile only. `tool/sync_native_config.dart` writes `APP_DOMAIN` into `AndroidManifest.xml` and the iOS `xcconfig`; the deep-link guard fails on drift. No-op on desktop. |
| **Certificate pinning** | `ENABLED \| DISABLED` | Mobile only. Pins in `CERT_PINS` (`config/*.json`). Needs `crypto`. No-op on desktop. |
| **Platforms** | `android, ios, windows, macos, linux` | Must match §1. Web is not supported by the kit. |

### API providers

> One row per API the app talks to. Each has its own `ApiClient` and spec file `lib/core/api/providers/<name>_spec.dart` (R11). For `custom`, fill the `EnvelopeSpec` values (JSON paths relative to the response body; empty = not used). The app never reads this file at runtime: setup writes the values into the spec file.

| Provider | Envelope | Base URL source | Auth |
|---|---|---|---|
| `main` | `laravel-kit \| custom \| none` | `AppConfig.apiBaseUrl` (`APP_SCHEME` + `APP_DOMAIN`) | `core auth module \| none` |
| `<name>` | `custom` | `external_urls.dart` key `<KEY>` | `<bearer \| api key header \| none>` |

`EnvelopeSpec` values for each `custom` provider:

| Provider | `dataPath` | `messagePath` | `fieldErrorsPath` | `codePath` | `successRule` (`httpStatus \| booleanField`) | `successFieldPath` | `pagination` (items / current / last / perPage / total paths) |
|---|---|---|---|---|---|---|---|
| `<name>` | | | | | | | |

Presets: `EnvelopeSpec.laravelKit` (`{status, code, msg, data}`, `data.items` + `data.pagination`, field errors in `data.errors`) and `EnvelopeSpec.none` (raw REST, HTTP status decides).

## 9. Project-specific rules and exceptions [YOU]

> Anything that overrides a kit standard for this project only. Reference the rule ID and the ADR.

- _(none yet)_ — e.g. `Overrides R19: Crashlytics instead of Sentry (ADR-0001).`

## 10. Architecture adoption status [AUTO]

- **Current phase:** `0 — not analyzed` (see `templates/analysis-report.md` §8 for phases)
- **Last analysis report:** `docs/ai/analysis-YYYY-MM-DD.md`
- **Contract:** `docs/api/contract.yaml` — last import `YYYY-MM-DD`, lock current: `yes | no`
- **Open migration tasks:** _(none)_
- **Kit:** `v<KIT_VERSION>`, upgraded `YYYY-MM-DD` (from `v<old>`). Deferred: _(none)_ — written by `/upgrade-kit`

## 11. Versioning [AUTO → YOU confirm]

> The current app version lives **only** in `pubspec.yaml` → `version:`. Don't copy the number here. Rules: `standards/versioning.md` (R26).

- **Source of truth:** `pubspec.yaml` (`version: x.y.z+build`)
- **Scheme:** SemVer `0.MINOR.PATCH` + build number; each task bumps once and the build number goes up by one
- **Baseline:** `0.1.0+1` (or the existing project version found by `/analyze`)
- **Changelog:** `CHANGELOG.md` (Keep a Changelog)
- **Show version in the app:** `no | settings screen (package_info_plus — needs approval, R20)`
- **Git tags on release:** `only when asked | every bump`
