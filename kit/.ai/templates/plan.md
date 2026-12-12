# Plan: <task title>

- **Type:** feature | bugfix | refactor | import-api | api-sync | chore
- **Size:** S | M | L
- **Feature:** `<feature>` — existing | new (why a new one?)

## 1. Goal
<What the user/business gets. One paragraph.>

## 2. Acceptance criteria
- [ ] <Observable behavior 1>
- [ ] <Observable behavior 2>
- [ ] <Failure behavior: what the user sees on network error, validation error, 401/403>

## 3. Context found during inspection
- Existing related code: `<paths>`
- Pattern to follow: `<path of an existing similar implementation>`
- Versions/conventions that matter: `<e.g. riverpod_generator, freezed 3, go_router shell routes>`

## 4. Contract operations used (R9)

| Operation (`operationId` or `METHOD /path`) | Used by (repository method) | Request | Response schema | `x-inferred` fields |
|---|---|---|---|---|
| `GET /orders` | `OrderRepository.list` | `page` | `OrderList` | none |

- Endpoint missing from the contract? **Stop** — ask for `/import-api` or `/api-sync`.

## 5. Changes by layer

| # | Layer | File | Create / Modify | Purpose |
|---|---|---|---|---|
| 1 | Data (DTO) | `lib/features/x/data/x_dto.dart` | Create | Matches schema `X` |
| 2 | Domain | `lib/features/x/domain/x.dart` | Create | freezed model |
| 3 | Domain | `lib/features/x/domain/x_repository.dart` | Create | Interface |
| 4 | Data | `lib/features/x/data/x_repository_impl.dart` | Create | `ApiClient` calls |
| 5 | Presentation | `lib/features/x/presentation/x_providers.dart` | Create | Providers / `AsyncNotifier` |
| 6 | Presentation | `lib/features/x/presentation/x_screen.dart` | Create | Screen + widgets |
| 7 | Public API | `lib/features/x/x.dart` | Create | Routes + exports |
| 8 | App | `lib/app/router.dart` | Modify | Register routes in `appRoutes` |
| 9 | l10n | `lib/core/l10n/arb/app_en.arb`, `app_ar.arb` | Modify | New keys |
| 10 | Tests | `test/features/x/...` | Create | Repository, provider, screen |

## 6. State and navigation
- Providers: `<name>` — type (function / `AsyncNotifier`), keepAlive or autoDispose, why.
- Screen states: loading / error (retry) / empty / data.
- Routes: `<path>` — redirects or guards involved.

## 7. Localization
- New keys (all locales): `<key>` — `<en text>` / `<ar text>`
- RTL concerns: <...>

## 8. Config, native and packages
- Config keys added: none / `<KEY>` (every `config/*.json` + example, R15)
- Native files touched: none / `<path>`
- New packages: none / `<package + why>` (R20)

## 9. Cross-feature interaction
- Imports: `lib/features/<other>/<other>.dart` — allowed by `PROJECT.md §7`? yes / **needs approval**

## 10. Tests
- [ ] Repository: success, each failure type that matters, JSON from the contract example
- [ ] Provider: loading → data, error, each write method
- [ ] Screen: loading, error + retry, empty, data
- [ ] Business rule violation: <...>

## 11. Version
- Expected bump: **MINOR** | **PATCH**, build +1. Reason: <...> (`standards/versioning.md`)
- CHANGELOG section(s): Added | Changed | Fixed | Removed | Security

## 12. Risks, open questions, deviations
- Questions for the developer: <...>
- Rules deliberately relaxed (ID + reason): <...>

## 13. Steps (L tasks — each delivered step gets its own version bump)
1. <Step — deliverable — verification>
2. <...>

---
⏸ **Waiting for approval before implementation.**
