# Testing Standard (R24, R22)

Tests are part of the task. Mirror `lib/` under `test/`, mock with `mocktail`, and take payloads from the **contract's examples**, never from imagination. Skeletons: `.ai/templates/code/tests.md`.

## 1. What needs a test (R24)

| Code | Test | Tools |
|---|---|---|
| Repository (`data/`) | request path/query/body, DTO → domain mapping, one failure that matters | a fake `HttpClientAdapter` under a real `ApiClient` + `EnvelopeAdapter`; JSON from the contract |
| Domain model / business rule | plain unit test | none |
| Provider with logic / `AsyncNotifier` | state transitions, invalidation, error propagation | `ProviderContainer` with overrides, `mocktail` repository |
| Screen | loading, error (message and retry), empty, data | widget test, `ProviderScope` overrides, `AppLocalizations` delegates |
| Mapper / helper with branches | unit test | none |

A repository with no test, a business rule with no test, or a screen without its four states is incomplete work.

## 2. Patterns

- **Fake HTTP adapter.** Implement `HttpClientAdapter` to return a canned `ResponseBody` and record `RequestOptions`; build the client with `createDio(...)` + `EnvelopeAdapter(spec)`. Use the project's `mainEnvelopeSpec` (or the provider's spec) so envelope handling is covered too. Assert the request path (relative, no leading slash), method, query and body.
- **Contract examples.** Copy response bodies from `docs/api/contract.yaml` examples. A DTO that cannot decode the contract's own example is a bug in the DTO or the contract. `x-inferred` fields stay out of assertions the developer has not confirmed.
- **Providers.** `ProviderContainer(overrides: [repositoryProvider.overrideWithValue(mock)])`, `addTearDown(container.dispose)`. Assert `container.read(...)` after awaiting; assert errors are `AsyncError` holding an `ApiFailure`.
- **Widgets.** Wrap in `ProviderScope(overrides: ...)` and a `MaterialApp` with `AppLocalizations.localizationsDelegates` / `supportedLocales` and a fixed `locale`. Override the read provider (`overrideWith((ref) async => ...)`); never hit a repository. Cover loading by pumping once without settling. Run layout-sensitive tests once in RTL (`Locale('ar')`).
- **Time and randomness** are injected; no real `Future.delayed` waits, no network, no real secure storage (use a fake `TokenStore`/override).
- Tests are deterministic and independent of the host OS; inject platform checks (as the pinning module does).

## 3. The guards (`flutter test test/core/guards`)

Defined in `.ai/templates/code/guards.md` (and `security.md` for `deep_links_test`) and installed during `/setup-project`; they run in the full suite and fail the build on violations. Do not weaken or delete them; fix the code.

| Guard | What it catches |
|---|---|
| `no_hardcoded_urls_test` | `http(s)://` literals or the configured domain in `lib/` outside `lib/core/config/` (R13); allow a line with `// ai-kit:allow-url` and a reason |
| `layer_imports_test` | `dio` or `core/network` imported from `presentation/` or `domain/`; `flutter`, `data/` or `presentation/` imported from `domain/` (R3, R4) |
| `feature_boundaries_test` | a feature importing another feature's internals instead of `<feature>.dart` (R5) |
| `config_keys_test` | `config/*.json` files with different keys or order, or external keys repeating `APP_DOMAIN` (R13, R15) |
| `contract_lock_test` | `contract.lock.json` not matching `contract.yaml` (R10); skipped with no contract |
| `deep_links_test` (deep links module) | native Android/iOS domain drifting from `APP_DOMAIN` in `config/prod.json` (run the sync tool) |

Keep the module contract tests (`test/core/auth/auth_interceptor_test.dart`, `test/core/logging/error_reporting_test.dart`, `test/core/network/certificate_pinning_test.dart`) green whenever their modules are enabled (R24, R27): if one fails after your change, your change broke a core guarantee.

## 4. Running (R22)

Narrowest first, then everything (`WORKFLOW.md` Phase 4):

```
flutter test test/features/orders/data/order_repository_impl_test.dart
flutter test test/core/guards
flutter test
```

Report the real result of each. If something cannot run (no emulator, iOS on Windows, no device for integration tests), say which and why. `flutter analyze` and the format check are part of "green".

## 5. Integration and platform tests

Optional per project: `integration_test/` against a fake or staging backend, only when it adds confidence a widget test cannot (native plugins, deep links). They need approval as a plan item (extra package, possibly extra CI setup) and are reported as **not run** when the environment lacks a device.

## 6. Contract-driven tests after `/api-sync`

When an operation changes, update the example in the test **from the new contract**, run the repository test, and let the failing assertion show what else moves. Do not edit expected values to match a guess.
