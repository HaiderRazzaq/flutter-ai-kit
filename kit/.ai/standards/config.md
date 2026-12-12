# Config Standard (R13, R14, R15)

One domain, one place. Changing `site1.com` to `site2.com` is a one-file change in `config/<env>.json`.

## 1. Files

```
config/
├── dev.json      staging.json      prod.json            # real values for each environment
└── dev.example.json  staging.example.json  prod.example.json   # committed, fake values
```

Passed to the app with `--dart-define-from-file`:

```
flutter run --dart-define-from-file=config/dev.json
flutter build apk --release --dart-define-from-file=config/prod.json
```

- Environments are **config files**, not native flavors (no `productFlavors`, no extra iOS schemes). One `lib/main.dart`.
- The `*.example.json` files are committed with placeholder values. Whether the real files are committed is the project's decision: the domain is not a secret, but the kit does not force it.
- Reserved keys, in this order (R15): `FLAVOR`, `APP_SCHEME`, `APP_DOMAIN`, `SENTRY_DSN`, `CERT_PINS`; then one key per external URL.

```json
{
  "FLAVOR": "prod",
  "APP_SCHEME": "https",
  "APP_DOMAIN": "site1.com",
  "SENTRY_DSN": "",
  "CERT_PINS": "",
  "PAYMENT_API_URL": "https://pay.example.com/v2"
}
```

| Key | Meaning |
|---|---|
| `FLAVOR` | `dev`, `staging` or `prod` (anything else fails at start-up) |
| `APP_SCHEME` | `http` or `https` |
| `APP_DOMAIN` | a bare host, optionally with a port: `site1.com`, `localhost:8000` (on the Android emulator, use `10.0.2.2:8000` to reach the host machine; plain `http` on Android/iOS may require a dev-only cleartext exception, see `security.md` §4). No scheme, no path |
| `SENTRY_DSN` | empty = no reporting (see `errors-logging.md`) |
| `CERT_PINS` | comma-separated base64 SHA-256 pins; empty = pinning off (see `security.md`) |
| other keys | full URLs of external providers |

**No secrets (R14).** Everything in these files ships inside the app and is public. A private key, a bot token or a password stays on the backend, and the app asks the backend.

## 2. Same keys, same order (R15)

All six files must have identical keys in identical order. The guard `config_keys_test.dart` fails otherwise. A **new key** goes in three places in the same change:

1. every `config/*.json` and `*.example.json`, in the same position;
2. `lib/core/config/external_urls.dart` (one line in `externalUrlValues`, reading `String.fromEnvironment`);
3. this standard (add a row to the table above, or the project's own note in `PROJECT.md §8`).

Only `lib/core/config/app_config.dart` and `external_urls.dart` read the environment. Read an external URL with `ref.watch(appConfigProvider).external('PAYMENT_API_URL')`; a missing or empty key throws a clear error.

## 3. How URLs are derived (R13)

`AppConfig` builds every URL from `APP_SCHEME` and `APP_DOMAIN` with three patterns (mirrored in `PROJECT.md §4`):

| Name | Constant | Pattern |
|---|---|---|
| `website` | `websiteUrlPattern` | `{scheme}://{domain}` |
| `api` | `apiUrlPattern` | `{scheme}://{domain}/api` |
| `storage` | `storageUrlPattern` | `{scheme}://{domain}/storage` |

- `AppConfig.apiBaseUrl`, `websiteUrl`, `storageUrl` are the only way to get these URLs. Relative file paths from the server (images, attachments) are resolved with `AppConfig.resolveStorage(path)`; an absolute URL is returned as is.
- **Changing a pattern** (for example `api.{domain}` for a sub-domain API): edit the constant in `app_config.dart` **and** the table in `PROJECT.md §4`, plus the matching test in `test/core/config/`. This is an approved extension point (R27); everything else in the file is core.
- An external provider's URL is a full key of its own, since its domain does not follow yours.
- The no-hardcoded-URL guard fails on any `http://`, `https://` literal or the configured domain in `lib/` outside `lib/core/config/`. A literal that must stay (rare) carries `// ai-kit:allow-url` on the same line with a reason.

## 4. Changing the domain

1. Edit `APP_DOMAIN` (and `APP_SCHEME` if needed) in `config/dev.json`, `staging.json`, `prod.json`. The committed `*.example.json` files keep their placeholder values; never put a real domain there.
2. If deep links are enabled: `dart run tool/sync_native_config.dart --config config/prod.json` (section 6), then commit the native changes.
3. If pinning is enabled: put the new certificate's pin in `CERT_PINS` **before** releasing, and keep a backup pin (`security.md`).
4. Rebuild. No Dart file changes.

## 5. External URL keys: how to add one

External keys are **only** for third-party providers whose domain does not move with yours (e.g. `PAYMENT_API_URL`). Pages on your own site (`/privacy`, `/terms`, `/help`) must **not** be added as external keys (which would repeat `APP_DOMAIN` and miss a domain change): build them from `appConfig.websiteUrl.resolve('privacy')` instead. The `config_keys_test.dart` guard fails if an external key in `config/<env>.json` points to `APP_DOMAIN`.

Example: `PAYMENT_API_URL`.

1. Add `"PAYMENT_API_URL": ""` (a real URL in `dev`/`staging`/`prod`, a placeholder in the examples) to all six files at the end, same position everywhere.
2. In `external_urls.dart` add `'PAYMENT_API_URL': String.fromEnvironment('PAYMENT_API_URL'),` to `externalUrlValues`.
3. Use `external('PAYMENT_API_URL')`. Never copy the value into code.
4. Record the provider in `PROJECT.md §4` and `§8` (R15 requires the key to be documented).

## 6. Deep links (optional module)

Mobile only. `tool/sync_native_config.dart` reads `APP_DOMAIN` from a config file (default `config/prod.json`) and writes:
- Android: the App Links `intent-filter` host in `AndroidManifest.xml`;
- iOS: `ios/Flutter/DeepLinks.xcconfig` (included from `Debug.xcconfig` and `Release.xcconfig`) and `ios/Runner/Runner.entitlements` (associated domains).

```
dart run tool/sync_native_config.dart --config config/prod.json
```

- **Manual Xcode step (one time):** set `CODE_SIGN_ENTITLEMENTS` for the Runner target to `ios/Runner/Runner.entitlements`. The tool prints a reminder every run; it does not edit the Xcode project.
- `config/prod.example.json` carries the placeholder domain `example.com`: `config/prod.json` must hold the real domain before running the sync tool.
- The domain must be a real public host. The tool rejects `localhost` and any value with a **port**, scheme or path; an IP such as `127.0.0.1` is also unverifiable by App Links and Universal Links (the guard skips local domains). Use a real domain in `prod.json`.
- The deep-link guard fails when the native files drift from `APP_DOMAIN`; the fix is the command above. On desktop the module is a no-op.
- The hosting side (`assetlinks.json`, `apple-app-site-association`) belongs to the backend and is outside the kit.
- Validate any incoming link before navigating (`security.md`).
