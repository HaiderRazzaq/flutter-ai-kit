<!-- الاستخدام: الأمر الأول في أي مشروع (جديد أو قائم). تحليل فقط بدون تعديل الكود.
     Claude Code: /analyze  —  أدوات أخرى: انسخ النص كما هو واستبدل {{INPUT}}. -->

# Task: Architecture analysis (read-only)

Read `.ai/RULES.md`, `.ai/WORKFLOW.md`, `.ai/standards/architecture.md` and `.ai/PROJECT.md` first and adopt them as the architectural reference.

**Do not modify any source file.** The only file you may edit is `.ai/PROJECT.md` (sections marked [AUTO]), and only after showing me the values.

Inspect: `pubspec.yaml`, `pubspec.lock`, `analysis_options.yaml`, `lib/` (`main.dart`, `app/`, `core/`, `features/` or whatever structure exists), `test/`, `config/`, `docs/api/`, `tool/`, `android/`, `ios/`, `windows/`, `macos/`, `linux/` (manifests, entitlements, flavors), the state management, routing and HTTP approach in use, naming and import conventions. Use real commands (`flutter --version`, `dart --version`, `flutter pub deps --style=compact`, `flutter analyze`, `flutter test`) when available, and report their real output.

Produce a report following `.ai/templates/analysis-report.md` that covers:

1. Exact versions of Flutter, Dart and every package in `PROJECT.md §3` (from `pubspec.lock`).
2. Current structure: app code, platforms and tooling, and the API source.
3. Existing features and which files belong to each.
4. How well the structure fits Feature-First + the kit core (gap table and score): layers (R3, R4), feature boundaries (R5), Riverpod usage (R7), navigation (R8), config and URLs (R13, R15), auth (R16), localization and RTL (R18), error reporting (R19), tests (R24).
5. Files and folders that must be preserved, and why.
6. Organizational problems: duplication, coupling between features, business logic in widgets, `dio` used outside `data/`, hard-coded URLs or secrets (R13, R14), strings not localized, missing tests, legacy providers.
7. Proposed final structure for THIS project (real feature names, only folders that will have files).
8. An incremental migration plan that keeps the app working (phases, steps, verification per step, risks), one feature per step.
9. Open questions.

Also check:
- Whether the shared core and guards match `.ai/templates/code/` (`lib/core/**`, `lib/app/**`, `test/core/guards/`, `tool/contract_lock.dart`); list optional modules (`auth`, `sentry`, `pinning`, `deeplinks`) found or missing.
- Whether `config/dev.json`, `staging.json`, `prod.json` and their examples exist with the same keys in the same order (R15).
- The API contract: `docs/api/contract.yaml` and `docs/api/contract.lock.json` present, `dart run tool/contract_lock.dart --check` result, repository methods missing an operation reference (R9).
- The platforms in the project folders against `PROJECT.md §1` (and whether `web/` still exists).
- Any existing system version (`pubspec.yaml` `version:`, `CHANGELOG.md`, git tags) and recommend the starting version per `.ai/standards/versioning.md` (baseline `0.1.0+1`).

Then propose the values for `PROJECT.md` §3, §4, §5, §6, §10 and §11.

⏸ Stop after the report. Do not implement anything until I review the plan.

Extra context from me (may be empty): {{INPUT}}
