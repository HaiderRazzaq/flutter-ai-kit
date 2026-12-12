# Packages Standard (R20, R1)

The packages below are **pre-approved**: `/setup-project` installs them and nothing else needs justification. Any other package needs approval and a reason (R20), and an ADR when it shapes architecture.

**The kit pins no versions.** `flutter pub add` resolves the versions that fit the project's Flutter/Dart SDK; the real versions are recorded in `PROJECT.md §3` (R1) and read from `pubspec.lock`. Never copy a version from this file or from memory; read the installed version's documentation before using an API you are unsure about.

## 1. Mandatory (base)

Installed through `flutter pub add` during `/setup-project` for every project.

| Package | Section | Purpose |
|---|---|---|
| `flutter_riverpod`, `riverpod_annotation` | dependencies | state (R7) |
| `riverpod_generator` | dev | generated providers |
| `build_runner` | dev | code generation |
| `go_router` | dependencies | navigation (R8) |
| `dio` | dependencies | HTTP, used only behind `ApiClient` (R3) |
| `freezed_annotation` / `freezed` | dependencies / dev | immutable domain models |
| `json_annotation` / `json_serializable` | dependencies / dev | DTOs |
| `intl` | dependencies | formatting and ARB (R18) |
| `flutter_localizations` | dependencies (`sdk: flutter`) | `gen-l10n` delegates |
| `mocktail` | dev | mocks (R24) |
| `yaml` | dev | the contract lock tool (`tool/contract_lock.dart`) |
| `flutter_lints` (or the project's lint set) | dev | analysis rules (R17) |

## 2. Mandatory per enabled module

Added only when the module is on in `PROJECT.md §8`.

| Module | Package | Notes |
|---|---|---|
| `auth` | `flutter_secure_storage` | token storage (R16) |
| `sentry` | `sentry_flutter` | error reporting (R19) |
| `pinning` | `crypto` | SHA-256 of the leaf certificate; a **module-scoped dependency**, not part of base |
| `deeplinks` | none | native config only (`tool/sync_native_config.dart`) |

Disabling a module later removes its files and its package in one approved task (ADR).

## 3. Install

```
flutter pub add flutter_riverpod riverpod_annotation go_router dio freezed_annotation json_annotation intl
flutter pub add flutter_localizations --sdk=flutter
flutter pub add dev:build_runner dev:riverpod_generator dev:freezed dev:json_serializable dev:mocktail dev:yaml
flutter pub add flutter_secure_storage        # module: auth
flutter pub add sentry_flutter                # module: sentry
flutter pub add crypto                        # module: pinning
```

Run only the base commands plus the lines for the modules enabled in `PROJECT.md §8` (skipping packages already in `pubspec.yaml`). Never edit `pubspec.yaml` dependency lines by hand to add a package; use `flutter pub add` so the lock stays consistent. `intl` must satisfy the version `flutter_localizations` requires: if pub reports a conflict, use the version pub suggests.

`gen-l10n` needs `generate: true` under `flutter:` in `pubspec.yaml` (set it during `/setup-project`).

## 4. Linux: `flutter_secure_storage` needs `libsecret`

On Linux the token store uses the system keyring through `libsecret`:
- Build machine and CI: install the development package, for example `sudo apt-get install libsecret-1-dev libjsoncpp-dev` (Debian/Ubuntu).
- Machines that run the app: `libsecret-1-0` and a running keyring service (GNOME Keyring or KWallet's Secret Service).
- Without a keyring service, reading or writing the token fails; the session starts signed out (the token store failing never crashes start-up) but the user cannot stay signed in. Mention this in the project's install notes for Linux users.

macOS/iOS (Keychain) and Android (Keystore) need no extra system packages. macOS release builds need the Keychain entitlement in the app's entitlements file.

On Windows the token store uses DPAPI, but **building** the Windows app needs the Visual Studio component "C++ ATL for latest v143 build tools" (the plugin includes `atlstr.h`). Without it `flutter build windows` fails with `Cannot open include file: 'atlstr.h'` as soon as the auth module is enabled. Install it from the Visual Studio Installer (Individual components).

## 5. Adding a package (R20)

1. State the need and why existing packages or the SDK do not cover it.
2. Check maintenance (recent releases, null-safe, supports every platform in `PROJECT.md §1`; mobile-only packages need a desktop guard, R28), license and size.
3. Get approval (`WORKFLOW.md`: a new package makes the task at least size M).
4. `flutter pub add <name>`; record name, version, reason and ADR in `PROJECT.md §3` ("Other approved packages").
5. Wrap it behind the layer that needs it (`data/` or a core-style module); do not leak a vendor SDK into `presentation/`.

## 6. Not allowed without an ADR

A second state-management library, a second HTTP client next to `dio`, a second router, a local database, push notifications, analytics SDKs, and any SDK that collects personal data (R19).

## 7. Updates

Dependency updates are a PATCH task (`versioning.md`): `flutter pub upgrade` (or targeted `--major-versions`), regenerate code, run the full checks, then update `PROJECT.md §3`. A major bump that changes an API used by the core is reported to the kit instead of patched locally (R27).
