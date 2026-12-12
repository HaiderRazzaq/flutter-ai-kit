# Auth Standard (R16)

Authentication goes through the core **auth module** (`lib/core/auth/`, `.ai/templates/code/auth.md`, enabled in `PROJECT.md §8`). The kit defines auth **logic**, not screens: login, registration and two-factor screens are built per project with `/plan-feature`.

## 1. What the module provides

| Piece | Role |
|---|---|
| `TokenStore` | the only place a token is stored: `flutter_secure_storage` (Keychain, Keystore, libsecret, DPAPI). Never `shared_preferences`, files, provider state or logs |
| `Session` (`sessionProvider`, `AsyncNotifier<SessionState>`) | `Authenticated(token)` or `Unauthenticated()`; `signIn(token)`, `signOut()`, `signOutIf(token)`. Calls run one at a time in call order |
| `AuthInterceptor` | adds `Authorization: Bearer <token>` and reports a 401 |
| `authRedirect` + `authOverrides()` | the go_router redirect hook and the wiring (interceptor, redirect, router refresh) |
| `LaravelAuthRepository` + `laravelAuthRepositoryProvider` | the laravel-kit auth endpoints (only for `laravel-kit` auth style) |

`authOverrides()` is spread into `moduleOverrides()` inside `lib/app/module_overrides.dart` (`templates/code/core.md`).

## 2. Token rules

- The token lives in `flutter_secure_storage` only. It is never printed, logged, put in an error message, a Sentry field, a URL or a screen (R14, R16).
- `AuthInterceptor` sends it **only to the API origin** (same scheme, host and port as the Dio's base URL). Requests to another origin, including an external provider's absolute URL, never get it.
- `SessionState.toString` never contains the token. Keep it that way in any subclass or wrapper.

## 3. 401 handling

- A 401 on a request that carried the current token calls `signOutIf(token)` **once per token**: concurrent 401s, or a late 401 for an already-replaced token, do nothing extra. The 401 still reaches the caller as `UnauthorizedFailure`.
- `signOutIf` signs out only if that token is still the signed-in one, so a late rejection can never log out a newer sign-in. Signing out always ends `Unauthenticated`, even if the store fails to clear.
- Screens never handle a 401 by navigating. The session change makes the router re-run its redirects.

## 4. Redirects

- While the session is loading (the token is being read) the redirect returns `null`: the app does not flash the login page.
- Signed out on a private path → `/login?from=<the location>`.
- Signed in on a public path (`/login`, `/register`, `/forgot-password`, `/two-factor`) → back to `from` **only if it is a safe in-app path** (starts with a single `/`, no scheme, host or backslash, not itself public); otherwise `/`. A crafted link can never send a signed-in user off the app.
- Login screens must therefore live at `/login` (or pass another `loginPath`/`publicPaths` through the documented extension point) and read `from` only to pass it back to the router, never to navigate to it by hand.
- The auth module owns `routerRedirectsProvider`. A second redirect rule is composed into the auth module's list through the extension point; do not override the provider again from a feature.

## 5. The laravel-kit endpoints

`LaravelAuthRepository` calls, under the API base: `POST v1/auth/login`, `POST v1/auth/two-factor`, `POST v1/auth/register`, `POST v1/auth/forgot-password`, `POST v1/auth/email/verification-notification`, `GET v1/auth/user`, `POST v1/auth/logout`.

- Every auth request sends `device_name` (`laravelAuthRepositoryProvider` supplies this platform's name).
- `usernameField` and `emailField` default to `'email'`, matching `Fortify::username()` and `Fortify::email()` in `config/fortify.php`. If the backend changed `config/fortify.php` → `'username'` (for example `'phone'` or `'username'`), pass `usernameField` in `laravelAuthRepositoryProvider`.
- `login(identifier:, password:)` returns `LoggedIn(token, user)` or `TwoFactorRequired(challenge)`; finish with `twoFactor(challenge:, code: | recoveryCode:)`.
- The repository does **not** touch the session. The caller (a notifier behind the login screen) calls `ref.read(sessionProvider.notifier).signIn(result.token)`. On logout: call `logout()` (revokes the device token), then `signOut()` locally, even if the call fails.
- Wrong credentials return a `ValidationFailure` (`422`) on `usernameField` (default `email`); show it with the field errors.
- **Email verification (`MustVerifyEmail` + `verified` middleware):** when the Laravel `User` model implements `MustVerifyEmail`, protected feature endpoints return a `403` (`ForbiddenFailure`) while `user['email_verified_at'] == null`. Check `email_verified_at` on the current user (or handle that `403` while unverified) to show the email-verification screen with a button calling `resendVerification()`, rather than treating it as a generic permission error.
- The user map is untyped by design; the project maps it to its own `User` model in its feature (R4).

## 6. Other auth styles

- `PROJECT.md §8` records `Auth style: laravel-kit | custom`.
- `custom`: write your own repository in the auth-using feature's `data/` against the contract (R9); keep `Session`, `TokenStore`, the interceptor and the redirect from the core. Do not store tokens anywhere else.
- **No refresh tokens in 1.0.0.** The module has no refresh flow: an expired or revoked token is a 401 and the user signs in again. A backend that requires refresh needs a kit extension first (R27), not a project fork.

## 7. Screens are per project

Plan them with `/plan-feature` against the contract: login (email, password, errors under fields), two-factor, register, forgot password, email verification. They use the same layers as any feature (providers, `AsyncNotifier`s for the writes, `AsyncValueView` patterns, l10n keys in every locale). Any change to this module's behaviour, token storage or redirects is at least size M and needs approval (`WORKFLOW.md`).
