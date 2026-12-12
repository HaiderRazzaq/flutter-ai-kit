# API Contract Standard (R9, R10)

The app consumes an API it does not own. `docs/api/contract.yaml` (OpenAPI 3.x) is the **single source** of what exists: endpoints, fields, types, enum values, status codes. If it is not in the contract, it does not exist (R9).

```
docs/api/
├── sources/                  # original inputs, kept as received: <YYYY-MM-DD>-<name>.<ext>
├── contract.yaml             # the contract (the only thing code is checked against)
└── contract.lock.json        # generated fingerprint — never written by hand (R10)
```

## 1. Inputs accepted by `/import-api`

| Input | How it becomes the contract |
|---|---|
| **OpenAPI file/URL** | Copied and normalized only (stable ordering, 3.x). Nothing added. |
| **Postman collection** | Requests become paths; response examples become schemas. Every field inferred from an example is marked `x-inferred: true`. |
| **Free-form docs** (text, markdown, a pasted page) | The agent writes the contract. Anything not stated explicitly is marked `x-inferred: true` or gets an `x-question`. |
| **Laravel project path** (`laravel-kit` backends) | Read **read-only** (write **nothing** inside the Laravel project, R10): first confirm `routes/api.php` exists (in `laravel-react-ai-kit` the API is dormant until `/api` runs; if `routes/api.php` is missing or `.ai/PROJECT.md §8` says `API endpoints: DISABLED`, stop and ask the developer to enable the API in the Laravel project first). Then inspect: `routes/api.php` (paths, methods, route names → `operationId`, middleware including `auth:sanctum`, `verified`, `throttle:*`), `config/fortify.php` (`username` and `email` field names, enabled `features`: registration, resetPasswords, emailVerification, twoFactorAuthentication), `app/Models/User.php` (`MustVerifyEmail`), `app/Http/Requests/**` (Form Request rules → request fields/types; for `POST /api/v1/auth/register` also read `app/Actions/Fortify/CreateNewUser.php` and `app/Concerns/{ProfileValidationRules,PasswordValidationRules}.php` where registration fields live), `app/Http/Resources/**` (response fields inside `data`, `whenLoaded` as optional), `app/Features/*/Enums/**` (backed PHP enums → OpenAPI `enum` values), `config/app.php` (`locale`, `supported_locales` used by `SetApiLocale`), and the Laravel React AI Kit envelope (`{status, code, msg, data}`, list `data.items` + `data.pagination`, 422 in `data.errors`). A computed field in a Resource whose type is not certain from the code is `x-inferred`. |

Every input is saved first to `docs/api/sources/<YYYY-MM-DD>-<name>` (a path input is recorded as a note file with the path and the commit, not copied).

## 2. Markers

- `x-inferred: true` on a property or response: the agent deduced it; it is **unconfirmed**. Code may use it only after the developer confirms it in the review, and the report must list every inferred field still in use.
- `x-question: "<text>"` on an operation or property: something the sources do not answer. It is asked at the review gate; the answer replaces the marker.

Confirmed values lose the marker; they never silently disappear.

## 3. Required content per operation

- A stable `operationId` (for Laravel: the route name, e.g. `orders.index`) or at least a unique `METHOD /path`. Repositories cite it (R9).
- Request body/query schema, response schema for each documented status (200/201, 401, 403, 404, 422, 429), required fields, nullability, enum values.
- Auth: `security` per operation (bearer, API key header, none).
- Examples taken from the sources: tests use them verbatim (`testing.md`).

The `servers` entry is documentation only; **the app never reads it**. The base URL comes from `config/*.json` (R13).

## 4. The review gate

`/import-api` and `/api-sync` produce `.ai/templates/contract-review.md` filled in: endpoints, envelope detected, auth detected, inferred fields, open questions, and (for sync) the diff. The agent **stops**. Nothing is built on the contract until the developer approves it or answers the questions (`WORKFLOW.md`, Phase 2). Only after approval is the lock written.

## 5. The lock

`docs/api/contract.lock.json` fingerprints every operation (method, path, fields with types, which are required). It is deterministic and generated:

| Purpose | Command |
|---|---|
| Write the lock | `dart run tool/contract_lock.dart` |
| Verify it is current | `dart run tool/contract_lock.dart --check` |
| Show what changed against the existing lock | `dart run tool/contract_lock.dart --diff` |

- The AI never writes the lock by hand (R10). The guard `test/core/guards/contract_lock_test.dart` recomputes it from `contract.yaml` with the same code and fails on a mismatch, so a hand-edited contract or lock cannot pass CI.
- `--diff` lists added and removed operations, changed field types, and fields that became required (or optional). The lock covers only method, path, parameters, field types and required: enum values, descriptions, `x-inferred`/`x-question` markers and status-code-only changes are **not** in it, so review those with `git diff -- docs/api/contract.yaml`. `/api-sync` uses both as the base of its impact report.
- With no `contract.yaml` the guard is skipped (a project that has not imported yet).

## 6. Using the contract in code

- Every repository method has the operation reference comment; every DTO matches a schema (`feature.md` skeleton). Field names, types and nullability follow the schema; an enum value not in the contract is not coded.
- An endpoint or field the task needs that is **not in the contract → stop and ask** (R9). Do not guess, and do not add it to the contract yourself outside `/import-api` / `/api-sync` (R10).
- Authentication endpoints of a `laravel-kit` backend are covered by the core auth module (`auth.md`); they still appear in the contract so the lock covers them.

## 7. Changes after the first import

New or changed API docs → `/api-sync` (never hand edits to `docs/api/`). It imports the new docs into a temporary contract, runs `--diff`, maps each changed operation to the repository methods that cite it (search for the operation reference) and to the screens that use those providers, stops for approval, applies, regenerates the lock, and runs the checks. Keep the previous source file in `docs/api/sources/`; each import adds a new dated one.
