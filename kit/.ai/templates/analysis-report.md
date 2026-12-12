# Architecture Analysis Report — <project> — <YYYY-MM-DD>

> Read-only analysis. No files were modified. Save as `docs/ai/analysis-<date>.md` if the developer asks.

## 1. Technology versions
| Technology | Version | Notes (compatibility constraints) |
|---|---|---|
<Fill PROJECT.md §3 with the same data.>

## 2. Current structure
### 2.1 Application code
- Directory overview (top 2–3 levels of `lib/`, `test/`, `config/`, `docs/`, `tool/`).
- State management in use (Riverpod? Bloc? Provider? setState?), routing (`go_router`? Navigator?), HTTP layer (`dio`? `http`?).
- Patterns in use (repositories? services? fat widgets? singletons?).
- Auth implementation and where tokens are stored.
### 2.2 Platforms and tooling
- Enabled platforms (`android/`, `ios/`, desktop folders, `web/`), flavors/schemes, `analysis_options.yaml`, code generation, l10n setup.
### 2.3 API source
- Backend type (Laravel-kit project / external provider), documentation format, envelope detected, auth detected.

## 3. Existing features
| Feature | Files | Endpoints used | Screens | Notes |
|---|---|---|---|---|

## 4. Fit with Feature-First + the kit core
| Aspect | Current state | Target | Gap (none / small / large) |
|---|---|---|---|
| Layout (`app` / `core` / `features`) | | R2 | |
| Flow Screen → Provider → Repository → ApiClient | | R3 | |
| Pure `domain/` | | R4 | |
| Feature boundaries / coupling | | R5 | |
| Riverpod conventions | | R7 | |
| Navigation (`go_router`, `appRoutes`) | | R8 | |
| Contract as single source | | R9, R10 | |
| Envelope handling | | R11 | |
| Error model (`ApiFailure`) | | R12 | |
| Domain and URLs in one place | | R13 | |
| Secrets / config files | | R14, R15 | |
| Strict Dart | | R17 | |
| Localization and RTL | | R18 | |
| Tests of business rules | | R24 | |
| Core files from the kit | | R27 | |

Overall score: <x/10> with one-paragraph justification.

## 5. Must be preserved (do not move)
| Path | Reason |
|---|---|
| `android/`, `ios/`, desktop folders | Platform projects (change only with approval) |
| `pubspec.yaml` `version:` | App version source (R26) |
| Generated files (`*.g.dart`, `*.freezed.dart`, l10n output) | Build output |
| Existing release signing, bundle ids, store listing config | Release continuity |
| Existing auth/token code | Replace only through an approved plan (R16) |

## 6. Problems found
| # | Category | Location | Problem | Severity (high/med/low) | Rule |
|---|---|---|---|---|---|
Categories: organization, duplication, coupling, fat widget, hard-coded URL/domain, secret in code, missing contract match, swallowed error, missing localization, missing tests, naming.

## 7. Proposed final structure
<Tree for THIS project, using the real feature names from §3. Only directories that will contain files.>

## 8. Incremental migration plan

Each phase leaves the app fully working and all checks green. One feature per step.

| Phase | Goal | Steps | Verification | Risk |
|---|---|---|---|---|
| 0 | Baseline | Fill PROJECT.md; run analyze, tests and a debug build; record current failures | All checks recorded | none |
| 1 | Safety net | Add tests for the riskiest flows; import the API docs into the contract (`/import-api`) | Tests green; lock current | low |
| 2 | Core | Apply the kit core (`/setup-project` / `/reconcile-kit`): config, `ApiClient`, errors, l10n, guards | analyze + tests green | med |
| 3..n | Move feature `<X>` | DTOs from the contract → domain models → repository → providers → screens → routes → strings | Tests + analyze green after each | med |
| n+1 | Enforce | Turn guards fully strict; remove dead code; update PROJECT.md §6–§7 | All green | low |

For each feature step list: files to move, imports to update, tests that prove nothing changed.

## 9. Open questions for the developer
1. <...>
