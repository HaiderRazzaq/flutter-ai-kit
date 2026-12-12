# Code Review Checklist

Use for self-review before delivery and for reviewing any diff. Report findings as:
`[severity: blocker | major | minor | nit] file:line — problem — rule ID — suggested fix`

## 1. Correctness
- Does the code do what the plan / ticket says? Edge cases: empty list, null, zero, duplicates, double taps, rapid retries.
- Async safety: no `BuildContext` use across `await` without a `mounted` check; no state set after dispose; requests cancelled or ignored when the screen is gone.
- Error paths: what happens when the repository throws? Does the user see a sensible message and a retry (R12)?

## 2. Architecture
- Flow is Screen → Provider → Repository → ApiClient? Any `dio` or `core/network` import in `presentation/` or `domain/`? (R3)
- `domain/` pure Dart (no `flutter`, no `dio`, no DTOs)? DTO → model mapping in `data/`? (R4)
- Cross-feature imports only through `<feature>.dart`, in a direction allowed by `PROJECT.md §7`? (R5)
- New abstraction justified (UseCase, base class, interface)? Folders actually contain files? (R6)
- Files in the right place (`standards/architecture.md`)? Shared widgets in `core/widgets/` truly generic? (R2)
- Core files untouched except through their extension points? (R27)

## 3. State (Riverpod)
- Providers generated with `@riverpod`; writes are `AsyncNotifier` methods; no legacy providers? (R7)
- No screen state in `keepAlive` global providers? `ref.watch` in `build`, `ref.read` in callbacks?
- Loading, error, empty and data states all handled (`AsyncValueView`)?

## 4. Contract and API
- Every repository method has its operation reference comment, and the endpoint exists in `docs/api/contract.yaml`? (R9)
- DTO fields, types and nullability match the contract schema? Any `x-inferred` field used without being flagged in the report?
- Contract or lock changed outside `/import-api` / `/api-sync`? Lock hand-written? (R10) → **blocker**
- Any envelope-unwrapping or response-shape logic in the project instead of `EnvelopeSpec`? (R11)
- Failures are `ApiFailure`; nothing swallowed, no raw exception text shown? (R12)

## 5. Config, security and secrets
- Any URL, host or domain literal in `lib/` outside `lib/core/config/`? (R13)
- Any secret, token, key or password in code, `config/*.json` or logs? (R14)
- Config keys identical and in the same order in every `config/*.json` and `*.example.json`? (R15)
- Tokens only in secure storage; auth only through the core auth module? (R16)
- Error reporting only through the core logging module, no personal data? (R19)
- Native file changes (manifest, entitlements) justified and covered by the sync guard when deep links are on?

## 6. UI and localization
- Screens thin, widgets small and reusable, `const` constructors used?
- Every visible string from `AppLocalizations`, with a key in every ARB file? (R18)
- RTL-safe: `EdgeInsetsDirectional`, `AlignmentDirectional`, no hard-coded left/right?
- Accessibility: semantic labels, tap targets, text scaling does not overflow.
- Behaves on every enabled platform; mobile-only code guarded (R28).

## 7. Dart quality
- Strict analysis clean; no `dynamic` outside JSON decoding; no needless `!` or `// ignore`? (R17)
- Generated files (`*.g.dart`, `*.freezed.dart`, l10n output) regenerated, not hand-edited? (R23)

## 8. Tests
- Repository tests with a fake `ApiClient`/`Dio` adapter and JSON from the contract examples? (R24)
- Provider tests with `ProviderContainer` + overrides; widget tests for loading, error, empty, data?
- Would the tests fail if the feature broke? Business rules covered (success, failure, rule violation)?

## 9. Dependencies
- New package? Approved, justified and recorded in `PROJECT.md §3`, or in the mandatory list? (R20)

## 10. Version
- `pubspec.yaml` `version:` bumped exactly once with the right part, build number +1? `CHANGELOG.md` entry clear and dated? `.ai/KIT_VERSION` untouched? (R26)

## 11. Hygiene
- Naming per standards; no dead code, `print`, `debugPrint` leftovers, commented-out blocks, TODOs without owner.
- Only task-related files changed (R23).
