<!-- الاستخدام: مرة واحدة في كل مشروع جديد بعد flutter create وبعد تثبيت الحزمة.
     يكتشف الإصدارات، يملأ PROJECT.md، يثبّت الحزم الإلزامية، يبني النواة والحراس من القوالب، وينشئ config/.
     Claude Code: /setup-project "<اسم المشروع، وثائق الـ API أو مسار Laravel، ملاحظات>"  —  أدوات أخرى: انسخ واستبدل {{INPUT}}. -->

# Task: Set up a new project (core, config, packages, guards, baseline)

Project name / notes / API source from me: {{INPUT}}

Read `.ai/RULES.md`, `.ai/WORKFLOW.md`, `.ai/PROJECT.md`, `.ai/standards/architecture.md`, `.ai/standards/networking.md`, `.ai/standards/config.md`, `.ai/standards/auth.md`, `.ai/standards/packages.md`, `.ai/standards/api-contract.md`, `.ai/templates/config.template.json`, `.ai/templates/code/core.md` and `.ai/templates/code/guards.md` first (plus `auth.md`, `logging.md`, `security.md` under `.ai/templates/code/` for any optional modules requested).

This is size **M**. Do steps 0-2, show me the plan and the values, then ⏸ wait for my approval before changing files.

## 0. Safety check - is this really a new project? (always first, read-only)

| Signal | How to check |
|---|---|
| Version moved past the baseline | `pubspec.yaml` `version:` other than `1.0.0+1` (the `flutter create` default) or `0.1.0+1`, or `CHANGELOG.md` has entries after `0.1.0+1` |
| Project code exists | `lib/` has more than the generated `main.dart`, or `lib/features/` exists |
| Core already present | `lib/core/` or `lib/app/` has files |
| Config exists | `config/*.json` exists |
| Contract exists | `docs/api/contract.yaml` exists |
| Profile filled | `PROJECT.md §1` has real values instead of `<...>` placeholders |
| Tests of its own | files in `test/` other than the default `widget_test.dart` |
| Git history of work | more than the initial commits of `flutter create` and the kit install |

**Resume rule (interrupted setup):** if `lib/features/` does not exist, `pubspec.yaml` `version:` is still `1.0.0+1` or `0.1.0+1` (with no entries after `0.1.0+1` in `CHANGELOG.md`), and the only files present beyond `flutter create` and the kit install are partial core/guard/config files from `.ai/templates/code/`, treat this as an interrupted setup and **resume NEW PROJECT MODE** from the first incomplete step (tell me which steps are already done).

**Otherwise, if any signal is present -> EXISTING PROJECT MODE.** Stop and tell me which signals you found. Work only like this:
- Produce a **read-only gap report** against the kit (core, guards, config, packages, contract, `PROJECT.md`).
- Recommend `/reconcile-kit` for the full comparison; offer each missing piece here only as a separate opt-in item and apply only what I approve by name.
- **Never overwrite** existing files: if a file already exists and differs from the template, show the diff and let me decide.
- Bump the version only if a file was actually changed.

**If no signal is present -> NEW PROJECT MODE.** Continue. Every step is idempotent: if a piece exists, skip it and say so.

## 1. Detect (read-only)
- `flutter --version`, `dart --version`; the SDK constraint in `pubspec.yaml`; the Dart package name (`name:` in `pubspec.yaml`); the application id / bundle id from `android/app/build.gradle*` and `ios/Runner.xcodeproj`.
- Installed versions of every package in `PROJECT.md §3` (`pubspec.lock`; most will be absent yet, which is fine).
- Which platform folders exist (`android`, `ios`, `windows`, `macos`, `linux`, and `web`).
- The project is a git repository; if not, stop and ask me to run `git init && git add -A && git commit -m "chore: flutter create + AI kit"` first.
- `git status` is clean except for the kit install (`.ai/`, `.claude/commands/`, `AGENTS.md`, `CLAUDE.md`, `CHANGELOG.md`); if not, stop and tell me.

## 2. Ask me for anything missing (one grouped question)
- **Display name**, business domain (2-3 lines), user roles.
- **Platforms** (R28): default Android, iOS, Windows, macOS, Linux. **Web is not supported** and `web/` will be deleted if present: ask me to **confirm the deletion of `web/`** (list what is in it). Ask separately before deleting any other platform folder I do not want.
- **UI languages** and default locale; whether RTL is required (`PROJECT.md §2`).
- **API source**: a Laravel project path (`laravel-kit`), an OpenAPI file/URL, a Postman collection, free-form docs, or none yet.
- **Per API provider** (main first): envelope (`laravel-kit`, `custom` or `none`; for `custom` the JSON paths of `EnvelopeSpec`: `dataPath`, `messagePath`, `fieldErrorsPath`, `codePath`, success rule, pagination keys), base URL source (the app domain, or an external URL key) and auth. Do not guess: if the docs are available, read them first and propose the values.
- **Modules** (`PROJECT.md §8`): Auth (and style `laravel-kit` or `custom`), Sentry, Deep links (needs a real public domain), Certificate pinning. State what each needs: `flutter_secure_storage` (+ `libsecret` on Linux, + the Visual Studio "C++ ATL" component on Windows), `sentry_flutter`, `crypto`, the native sync tool.
- **Environments**: `APP_SCHEME` and `APP_DOMAIN` for `dev`, `staging`, `prod` (bare host, no scheme or path); the Sentry DSN if enabled (the DSN is public; never ask for secrets); certificate pins if pinning is enabled (at least two per environment, or empty for dev); external URL keys.
- Are the real `config/*.json` committed or git-ignored? (record the decision in `PROJECT.md §9`).
- Offer to create `.vscode/launch.json` with `"args": ["--dart-define-from-file=config/dev.json"]` so VS Code's Run button passes the config file instead of failing at start-up with `ArgumentError (FLAVOR)` (ask for confirmation, or skip if `.vscode/launch.json` already exists).
- `config/prod.example.json` holds the placeholder domain `example.com`: `config/prod.json` must hold the real production domain before `sync_native_config` runs and before any release.

## 3. After approval - implement (NEW PROJECT MODE only)
1. **Remove `web/`** (only after the confirmation in step 2) and any other platform folder I named.
2. **Packages & project settings** (`.ai/standards/packages.md` §3):
   - Run `flutter pub add` for the mandatory base packages and for the packages of each enabled module (`auth` -> `flutter_secure_storage`, `sentry` -> `sentry_flutter`, `pinning` -> `crypto`).
   - Set `generate: true` under `flutter:` in `pubspec.yaml`.
   - Ensure `.gitattributes` includes `*.dart text eol=lf`, `*.json text eol=lf`, `*.yaml text eol=lf`, and `*.arb text eol=lf`.
3. **Core & architecture guards** (`.ai/templates/code/core.md` and `.ai/templates/code/guards.md`):
   - Replace `my_app` with the project's Dart `name:` from `pubspec.yaml`, and adapt to the installed versions in `pubspec.lock` if any package API changed (R1).
   - Write `analysis_options.yaml`, `l10n.yaml`, `lib/main.dart`, `lib/app/*`, `lib/core/*`, `tool/contract_lock.dart`, `tool/src/contract_fingerprint.dart`, and `test/core/guards/*` (remove the default counter `test/widget_test.dart`; if `lib/main.dart`, `analysis_options.yaml` or `test/widget_test.dart` was already edited from the `flutter create` default, confirm with me before replacing/removing it).
4. **Optional modules** (for each module enabled in step 2):
   - **Auth** (`.ai/templates/code/auth.md`): write `lib/core/auth/*` and `test/core/auth/auth_interceptor_test.dart`, and spread `...authOverrides()` into `moduleOverrides()` in `lib/app/module_overrides.dart`.
   - **Sentry** (`.ai/templates/code/logging.md`): write `lib/core/logging/error_reporting.dart` and `test/core/logging/error_reporting_test.dart`, and register `sentryBootstrapHook` in `lib/app/bootstrap_hooks.dart`.
   - **Certificate pinning** (`.ai/templates/code/security.md`): write `lib/core/network/certificate_pinning.dart`, `lib/core/network/pinning_overrides.dart` and `test/core/network/certificate_pinning_test.dart`, and spread `...pinningOverrides()` into `moduleOverrides()`.
   - **Deep links** (`.ai/templates/code/security.md`): write `tool/sync_native_config.dart`, `tool/src/native_config.dart` and `test/core/guards/deep_links_test.dart`, then run `dart run tool/sync_native_config.dart --config config/prod.json` once `config/prod.json` has the real domain, and remind me of the one-time manual Xcode step (`CODE_SIGN_ENTITLEMENTS` = `ios/Runner/Runner.entitlements`).
5. **Main API spec**: write `lib/core/api/providers/main_spec.dart` so `mainEnvelopeSpec` is `EnvelopeSpec.laravelKit`, `EnvelopeSpec.none`, or a `const EnvelopeSpec(...)` built from the `custom` values I confirmed (R11). Never write envelope-unwrapping logic. A second provider follows `.ai/standards/networking.md` section 5 and gets an ADR.
6. **Config**: create `config/dev.example.json`, `staging.example.json`, `prod.example.json` (placeholder domains such as `localhost:8000` / `staging.example.com` / `example.com`) and `config/dev.json`, `staging.json`, `prod.json` from `.ai/templates/config.template.json` with the confirmed values, keeping identical keys and order across all six files (R15). Add each external URL key to **every** config and example file and to `lib/core/config/external_urls.dart` (`.ai/standards/config.md` section 5). If the real config files are git-ignored, add them to `.gitignore`. Put no secret in any of them (R14).
7. **Localization**: ensure `lib/core/l10n/arb/` has an ARB file for every UI language I confirmed (translate the core keys), then run `flutter gen-l10n`.
8. **Code generation**: run `dart run build_runner build --delete-conflicting-outputs`.
9. **Version**: set `version: 0.1.0+1` in `pubspec.yaml` and date the baseline entry in `CHANGELOG.md`.
10. **`PROJECT.md`**: fill §1-§5 and §8 (modules, API providers, the `EnvelopeSpec` values) with the confirmed values; §3 from `pubspec.lock`; §9 with the config-commit decision. Leave §6-§7 empty.
11. **VS Code launch config** (if I approved it in step 2 and `.vscode/launch.json` does not exist): write `.vscode/launch.json` passing `"args": ["--dart-define-from-file=config/dev.json"]`.
12. **API docs**: if I gave API docs or a Laravel path, continue with `.ai/prompts/11-import-api.md` using that input (the contract review is its own gate). If I gave none, say that no endpoint can be used until `/import-api` runs (R9).

## 4. Verify (real output, R22)
Run the `PROJECT.md §5` commands in the order of `WORKFLOW.md` Phase 4 and show the results: `dart format --output=none --set-exit-if-changed lib test tool`, build_runner, `flutter gen-l10n`, `flutter analyze`, `flutter test` (core tests and guards must pass), and a debug build for Android and for the desktop OS of this machine with `--dart-define-from-file=config/dev.json`. Anything that cannot run here (iOS/macOS builds on Windows, other desktop OSes, no SDK for a platform) is reported as **not run**, with the reason.

## 5. Deliver
- The setup itself is the baseline `0.1.0+1`; do not bump again.
- Report using `WORKFLOW.md` Phase 6.2, plus: modules enabled, files written, the `EnvelopeSpec` written, config keys, open decisions (committed configs, Xcode step, pins), and what is still needed from me. Include the run command `flutter run --dart-define-from-file=config/dev.json` (a plain `flutter run` fails at start-up with `ArgumentError (FLAVOR)`). A desktop or Android build that fails only because of the machine (missing ATL, unaccepted Android licenses) is reported as an environment issue with the fix from `standards/packages.md`, not as a kit failure.
