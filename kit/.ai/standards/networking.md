# Networking Standard (R11, R12)

All HTTP goes through `ApiClient`, which uses a `Dio` built by the core and an `EnvelopeAdapter` driven by an `EnvelopeSpec`. Only `data/` repositories touch it (R3).

## 1. `ApiClient`

Every method returns a decoded value or throws an `ApiFailure`; nothing else escapes.

| Method | Use |
|---|---|
| `get<T>(path, {query, decode})` | read one value |
| `getPage<T>(path, {query, decodeItem})` | read a paginated list → `Paginated<T>` |
| `post<T>` / `put<T>` / `patch<T>` / `delete<T>` `(path, {body, decode})` | writes; `decode` receives the unwrapped data (`null` for `data: null`) |

- Paths are relative to the API base URL (`AppConfig.apiBaseUrl`); a leading slash is stripped. Never write a host or scheme (R13).
- `decode` is where `dynamic` is allowed (R17): cast the unwrapped data and call `Dto.fromJson`. Use `Object?` everywhere else.
- Every repository method carries its operation reference in a comment directly above it (R9):

```dart
// operationId: orders.show  (GET /orders/{id})
@override
Future<Order> get(int id) async { ... }
```

Skeletons: `.ai/templates/code/feature.md`.

## 2. Failures (R12)

`ApiFailure` is sealed; the repository does not catch it.

| Failure | When |
|---|---|
| `NetworkFailure` | no connection, DNS, bad certificate (pinning) |
| `TimeoutFailure` | connect, send or receive timeout |
| `UnauthorizedFailure` | 401 |
| `ForbiddenFailure` | 403 |
| `NotFoundFailure` | 404 |
| `ValidationFailure` | 422; `fieldErrors` map, `errorsFor(field)` |
| `RateLimitedFailure` | 429; `retryAfter` when the header is present |
| `ServerFailure` | 5xx |
| `UnknownFailure` | anything else, including decode errors |

Providers surface them as `AsyncValue.error`; screens render them with `AsyncValueView` / `ErrorView` and `failureMessage(error, l10n)`, which shows the server's message when present and a localized text otherwise. Never show `e.toString()` and never parse error bodies in a feature.

## 3. `EnvelopeSpec` (R11)

The response shape is declared, never coded. `EnvelopeAdapter` does the reading; a project only supplies a spec.

| Field | Meaning (JSON paths relative to the body; `null` = not used) |
|---|---|
| `dataPath` | where the payload lives; `null` = the whole body |
| `messagePath` | human-readable message |
| `fieldErrorsPath` | validation errors `field -> [messages]` |
| `codePath` | an integer status code inside the body |
| `successRule` | `SuccessRule.httpStatus` (any 2xx) or `SuccessRule.booleanField` (2xx **and** the field is `true`) |
| `successFieldPath` | the boolean field for `booleanField` |
| `pagination` | `PaginationKeys(itemsPath, currentPagePath, lastPagePath, perPagePath, totalPath)`, relative to the unwrapped data |

Presets:
- `EnvelopeSpec.laravelKit` — `{status, code, msg, data}`; lists `data.items` + `data.pagination`; field errors in `data.errors`.
- `EnvelopeSpec.none` — raw REST: the body is the data and the HTTP status decides.

A custom spec is a `const EnvelopeSpec(...)` with the paths of that provider. If a provider's shape cannot be described this way, **stop**: the fix is to extend the core in the kit (R27), not to write adapter code in the project.

## 4. Where the spec lives

- Main API: `lib/core/api/providers/main_spec.dart` holds `const EnvelopeSpec mainEnvelopeSpec = ...;`. `/setup-project` rewrites this one constant (to a preset or to a custom spec built from `PROJECT.md §8`); `/import-api` may update it when the docs show a different envelope.
- `mainApiClientProvider` (in `lib/core/api/api_providers.dart`) builds `ApiClient(dio: ..., adapter: EnvelopeAdapter(mainEnvelopeSpec))`. Repositories read it: `ref.watch(mainApiClientProvider)`.

## 5. A second API provider

For each additional API (payments, a CMS):

1. Record it in `PROJECT.md §8 → API providers` (envelope, base URL source, auth) and write an ADR (`.ai/templates/adr.md`).
2. Add its full URL as an external key in every `config/*.json` and in `external_urls.dart` (see `config.md`). The key is a whole URL because its domain does not follow `APP_DOMAIN`.
3. Create `lib/core/api/providers/<provider>_spec.dart` with `const EnvelopeSpec <provider>EnvelopeSpec = ...;`.
4. Add the Dio and client providers next to the main ones, using the core factory, with its own interceptors:

```dart
@Riverpod(keepAlive: true)
Dio paymentsDio(Ref ref) => createDio(
  baseUrl: ref.watch(appConfigProvider).external('PAYMENT_API_URL'),
);

@Riverpod(keepAlive: true)
ApiClient paymentsApiClient(Ref ref) => ApiClient(
  dio: ref.watch(paymentsDioProvider),
  adapter: const EnvelopeAdapter(paymentsEnvelopeSpec),
);
```

This is project code in a new file under `lib/core/api/providers/`, not an edit of a core file. Never add the main API's auth interceptor to another provider's Dio: tokens are sent to the API origin only (`security.md`). If the provider needs its own key header, add an interceptor for it, with the key coming from the backend, not from the app (R14).

## 6. Pagination

`getPage` returns `Paginated<T>` (`items`, `currentPage`, `lastPage`, `perPage`, `total`, `hasMore`, `map`). Request the next page with the API's page parameter from the contract (`query: {'page': next}`); do not invent parameters.

## 7. Locale and timeouts

`LocaleInterceptor` adds `Accept-Language` from the app locale to every request (see `localization.md`). Defaults: 15 s connect, 30 s receive. Dio accepts every status; classification is the adapter's job, so never set `validateStatus` in a feature.
