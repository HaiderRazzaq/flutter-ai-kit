# Architecture Standard (R2–R6, R8, R28)

Feature-First on top of the shared core (`.ai/templates/code/core.md`). The app has **no backend of its own**: it consumes an API described by `docs/api/contract.yaml` (R9).

## 1. The tree

```
lib/
├── main.dart            # one entry point; the environment comes from config/<env>.json
├── app/                 # MaterialApp, go_router, bootstrap, theme, locale switching
├── core/                # shared foundation (templates/code/): config, network, api (EnvelopeAdapter),
│                        # errors, auth, logging (Sentry), l10n, generic shared widgets only
└── features/
    └── <feature>/                  # snake_case business name: orders, categories
        ├── data/                   # DTOs (json_serializable) matching contract schemas, repository impl
        ├── domain/                 # freezed models, repository interface, business rules (pure Dart)
        ├── presentation/           # providers (riverpod_generator), screens, widgets
        └── <feature>.dart          # the feature's only public surface
test/                               # mirrors lib/ + test/core/guards/
config/                             # dev.json, staging.json, prod.json (+ *.example.json)
docs/api/                           # sources/, contract.yaml, contract.lock.json
tool/                               # contract_lock.dart, sync_native_config.dart (deep links)
```

Only create the folders that will hold files (R6). A feature with no business rules has no `domain/` model beyond what the screens need; do not add empty layers.

## 2. The flow (R3)

```
Screen / widget  →  Provider  →  Repository  →  ApiClient  →  Dio
(presentation)      (presentation) (domain interface, data impl)  (core)
```

- Screens and widgets read providers. They never call a repository or `ApiClient` directly.
- Providers call the repository **interface** from `domain/`.
- The implementation lives in `data/`, uses `ApiClient` only, and maps DTO → domain model.
- `presentation/` and `domain/` never import `package:dio/...` or `lib/core/network/...`. The layer guard in `test/core/guards/` fails the build if they do.

## 3. Layer rules

| Layer | May import | Must not import |
|---|---|---|
| `domain/` (R4) | Dart SDK, `freezed_annotation`, `core/api/paginated.dart`, `core/api/api_failure.dart`, other `domain/` files of the same feature | `flutter`, `dio`, `data/`, `presentation/`, DTOs |
| `data/` | `domain/`, `core/api/*`, `json_annotation` | `presentation/`, `flutter` widgets |
| `presentation/` | `domain/`, `data/` providers (the `*_repository_provider.dart` file), `core/widgets`, `core/l10n` | `dio`, `core/network` |

- DTO → model mapping happens in `data/`. Business rules (totals, status transitions, validation of domain invariants) live in `domain/` models or small domain functions, never in widgets or DTOs.
- A repository interface in `domain/` is allowed because tests and `data/` need the seam. Do not add an interface for anything else (R6).
- `UseCase` classes only when one operation combines several repositories or carries a real business rule. Never one per call. No `BaseRepository`, no generic abstract classes without a second user.

## 4. Features talk through `<feature>.dart` (R5)

`lib/features/orders/orders.dart` exports what other features and the app shell may use: routes, public models, and public providers. Nothing else of the feature is importable from outside.

```dart
// lib/features/orders/orders.dart
import 'package:go_router/go_router.dart';
import 'package:my_app/features/orders/presentation/orders_screen.dart';

export 'domain/order.dart';

final List<RouteBase> ordersRoutes = [
  GoRoute(path: '/orders', builder: (context, state) => const OrdersScreen()),
];
```

- Another feature imports `package:my_app/features/orders/orders.dart`, never `.../orders/data/...`. The boundary guard enforces it.
- Allowed directions are listed in `PROJECT.md §7`. A new direction needs approval and an ADR. No cycles: if two features need each other, extract the shared part into one of them or into `core/` only if it is truly generic.

## 5. Routes and redirects (R8)

- Navigation goes through `go_router`. A feature exposes its routes from `<feature>.dart`; `appRoutes` in `lib/app/router.dart` registers them (`...ordersRoutes`).
- Redirects (signed-in only, onboarding) are `routerRedirectsProvider` hooks, never `if (!signedIn) context.go(...)` inside a screen. The auth module already owns the login redirect (see `auth.md`).
- Use `context.go` / `context.push` with route paths. No `Navigator.push` for app screens; dialogs and bottom sheets are fine.
- After changing `router.dart` (an extension point), run `dart run build_runner build --delete-conflicting-outputs`.

## 6. What belongs in `core/` (R2, R27)

`core/` holds the shared foundation from `.ai/templates/code/`: `config/`, `network/`, `api/`, `errors/`, `l10n/`, `widgets/`, and the enabled module folders (`auth/`, `logging/`). Customize it only through the extension points listed in `RULES.md` R27. A widget goes into `core/widgets/` only when it is generic (no feature vocabulary, no feature provider). A widget tied to one feature stays in that feature's `presentation/`.

## 7. Platforms (R28)

- Targets: the platforms in `PROJECT.md §1`; default Android, iOS, Windows, macOS, Linux. **No web**: `/setup-project` removes `web/` with the developer's approval.
- Mobile-only modules (certificate pinning, deep links) are no-ops on desktop and must not throw there.
- Platform-specific code is guarded with `Platform` / `defaultTargetPlatform` or lives behind a module. Tests inject the platform check (as the pinning module does with `isMobile`) instead of depending on the host OS.
- Layouts must adapt to window sizes: desktop windows are resizable. Avoid assumptions about phone-sized screens in shared widgets.

## 8. Existing projects

Do not rearrange everything at once. `/analyze` produces a migration plan; move **one feature per step**, keep the app green after each step, and build new features in the target structure immediately (`WORKFLOW.md`, last section). Never move code only to match the folder layout (R23).
