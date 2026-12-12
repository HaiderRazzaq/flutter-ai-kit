# Security Standard (R13, R14, R16, R19)

## 1. No secrets in the app (R14)

Everything inside an APK, IPA or desktop bundle can be extracted. So:
- No private key, bot token, API secret or password in Dart, `config/*.json`, assets or native files.
- A third-party call that needs a secret goes through the backend, which holds it; the app calls the backend.
- Values in `config/*.json` are public by design (domain, DSN, URLs, certificate pins).
- Never print a secret value in a log, a report or a commit.

## 2. Tokens and storage (R16)

- Auth tokens live only in `flutter_secure_storage` (Keychain on Apple, Keystore on Android, DPAPI on Windows, libsecret on Linux), through the auth module's `TokenStore`.
- Never in `shared_preferences`, plain files, provider state exposed to widgets, route parameters or logs.
- Anything else sensitive that must be stored (offline PII) needs approval and an ADR; prefer not to store it.
- **Tokens are sent only to the API origin.** `AuthInterceptor` adds `Authorization` only when the request's scheme, host and port match the Dio's base URL; a request to any other origin does not carry it. Do not work around this by adding headers by hand.
- **Never log tokens**: not in `debugPrint`, exceptions, breadcrumbs, Sentry tags, or error messages. `SessionState` hides the token from `toString`; keep it so.

## 3. Certificate pinning (optional module, mobile only)

Enabled in `PROJECT.md §8` (module `pinning`, needs `crypto`). Android and iOS only; desktop is a no-op and does not throw (R28).

- Pins are in `CERT_PINS` (`config/<env>.json`, comma-separated). Each pin is the **base64 SHA-256 of the leaf certificate's DER encoding**.
- The check runs **during the TLS handshake**, before any request bytes (including the bearer token) are sent: the client trusts no root certificates and accepts a certificate only if its leaf matches a pin. A valid chain with an unpinned leaf is rejected (it surfaces as a `NetworkFailure`). The response-time `validateCertificate` check repeats it as defense in depth.
- Configure **at least two pins**: the current certificate and a backup (the next certificate or a standby), so a certificate rotation does not lock users out.
- **Empty `CERT_PINS` means pinning is off.** Use it for `dev`; set pins for `staging` and `prod`.
- The pin is per leaf certificate: renewing the certificate changes it. Update `CERT_PINS` **before** the new certificate goes live, ship the app version with both pins, and only then retire the old one. Changing the domain means changing the pin.
- Compute a pin with OpenSSL and keep the command in the project's runbook:

```
openssl s_client -connect <host>:443 -servername <host> </dev/null 2>/dev/null \
  | openssl x509 -outform DER | openssl dgst -sha256 -binary | openssl base64
```

Pinning stops man-in-the-middle with a rogue CA; it is not a replacement for HTTPS or for server-side authorization.

## 4. Transport

- `APP_SCHEME` is `https` for `staging` and `prod`. `http` is for local development only (`localhost`).
- Never disable certificate validation (`badCertificateCallback => true`) anywhere, including tests that ship in `lib/`.
- Platform cleartext exceptions (Android network security config, iOS ATS) are native changes: they need a plan and approval, and are scoped to `dev`.

## 5. Logs and reports (R19)

- No tokens, passwords, codes, or request/response bodies containing personal data in logs. No query strings with identifiers in logged URLs.
- Error reporting is the core logging module only, scrubbed, off in `dev` (`errors-logging.md`).

## 6. Deep links

Deep links are **input from outside**. Before navigating to anything derived from an incoming link:
- Parse with `Uri.tryParse`, check the host equals the configured `APP_DOMAIN` (from `AppConfig`) and the path is one the app routes.
- Validate and type every parameter (ids as ints, enums from a known set); a bad link goes to a safe screen, never throws.
- Never forward a link-supplied URL to a `WebView`, the network layer or an external-URL launcher.
- A `from=` redirect parameter follows the same rule as the auth redirect: safe in-app paths only (`auth.md`).

## 7. Input and output

- Validate on the client for user experience; the server remains the authority. Show server `ValidationFailure` messages under the fields.
- Do not render server HTML as rich text without sanitizing; do not build URLs from user text by concatenation (use `Uri` builders).
- File uploads: check size and type before sending; never trust a file name from the server for a local path.

## 8. Dependencies and native code

- New packages need approval (R20); prefer well-maintained ones and read the installed version's docs (R1).
- Platform permissions (camera, location, notifications) are added only for a feature that needs them, with the justification in the plan, and declared minimally in the manifests.
- Keep `android/`, `ios/` and desktop native changes small and recorded in the plan (`WORKFLOW.md` treats them as at least size M).
