# Errors and Logging Standard (R12, R19)

## 1. Two separate things

| | What | Where |
|---|---|---|
| **Handling** errors for the user | `ApiFailure` → `AsyncValue.error` → `ErrorView` / `failureMessage` | `networking.md`, `ui.md` |
| **Reporting** errors to developers | Sentry through the core logging module | this file |

A handled failure (no network, validation error, 401) is **not** reported: it is expected. Reporting is for crashes and unexpected errors.

## 2. Handling (R12)

- Failures are `ApiFailure` (sealed). Providers expose them as `AsyncValue.error`; screens show them with the core widgets. Do not catch-and-swallow, do not show raw exception text, do not parse error bodies in features.
- Server messages (`message`) are already localized by `Accept-Language`; the localized fallbacks in `AppLocalizations` cover the rest (R18).
- `catch (e)` blocks that need to exist (cleanup, best-effort work) must say why in a comment and still not hide a failure the user needs to know about.

## 3. Reporting (R19)

- Reporting goes **only** through `lib/core/logging/` (`.ai/templates/code/logging.md`, `sentry_flutter`). Features never call a reporting SDK directly and never use `print`. Use `debugPrint` for local debugging and remove it before delivery.
- It runs when `shouldReport(config)` is true: **not in `dev`**, and only with a non-empty `SENTRY_DSN` in `config/<env>.json`. `dev` never reports (`shouldReport` is always false there).
- Start-up goes through `sentryBootstrapHook` in `lib/app/bootstrap_hooks.dart` (`templates/code/core.md`), which wraps `runApp`. Tracing is off; `sendDefaultPii` is off.
- Enabling or disabling the module after setup is a size M change with an ADR.

## 4. Scrubbing

Every event passes `scrubEvent` (`beforeSend`) before it leaves the device. It is fail-closed: if scrubbing throws, a minimal event (exception types and stack frames only) is sent instead.

What it removes:

| Field | Treatment |
|---|---|
| `user` | email, IP address, username, name, geo, data and extras cleared (the id is kept) |
| `request` | rebuilt with only the URL **without query string or fragment**, the method, and headers other than `authorization`, `proxy-authorization`, `cookie`, `set-cookie`; body, cookies and env dropped |
| exception values and message | query strings and fragments removed from every http(s) URL inside the text; message params dropped |
| stack frames | rebuilt with only `function`, `fileName`, `lineNo`, `colNo`, `package`, `module`, `inApp` (`absPath`, `contextLine` and `vars` dropped in both normal and fallback events) |
| breadcrumbs | message scrubbed the same way; data keys `body`, `data`, `request_body`, `response_body`, `query` removed; string values scrubbed |
| `extra` | cleared |

It leaves `tags` and `contexts` untouched (SDK device/OS/app info). **Projects must not put personal data in Sentry tags or contexts** (no email, phone, name, token, address, order contents): tags are for non-personal facts such as a feature name or a build type. A reviewer treats personal data in a tag as a blocker (R19).

## 5. Rules for code that logs or throws

- Never log or include in an exception message: tokens, passwords, one-time codes, full request/response bodies that may hold personal data, or query strings.
- Throw `ApiFailure` subtypes from `data/`; throw domain errors as small typed exceptions from `domain/` when a business rule is violated, and let the provider surface them as `AsyncValue.error`.

## 6. Alternatives

Crashlytics (or another reporter) instead of Sentry is a project exception: record it in `PROJECT.md §9` with an ADR (`.ai/templates/adr.md`) before adding the package (R20). The same scrubbing guarantees apply: no personal data, off in `dev`, one entry point in `lib/core/logging/`.

## 7. Tests

`test/core/logging/error_reporting_test.dart` (`.ai/templates/code/logging.md`) covers `scrubEvent` and `shouldReport`; keep it green. A project that adds its own reporting code adds tests for its scrubbing (R24).
