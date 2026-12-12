<!-- الاستخدام: عندما تتوفر وثائق API (OpenAPI، أو Postman، أو نص حر، أو مسار مشروع Laravel مبني بـ laravel-react-ai-kit) وتريد تحويلها إلى عقد.
     Claude Code: /import-api <ملف، أو رابط، أو نص ملصوق، أو مسار مشروع Laravel>  —  أدوات أخرى: انسخ واستبدل {{INPUT}}. -->

# Task: Import API docs into the contract (R9, R10)

Input from me (file, URL, pasted text or a Laravel project path): {{INPUT}}

Read `.ai/RULES.md`, `.ai/WORKFLOW.md`, `.ai/standards/api-contract.md`, `.ai/standards/networking.md` and `.ai/templates/contract-review.md` first. This is size **M** at least: the review is a gate.

## 1. Classify the input (per `standards/api-contract.md` section 1)
- **OpenAPI** (file or URL): copy and normalize only.
- **Postman collection**: requests become paths; response examples become schemas; every inferred field gets `x-inferred: true`.
- **Free-form docs**: write the contract from the text; mark everything not stated explicitly with `x-inferred: true` or `x-question`.
- **Laravel project path** (a `laravel-kit` backend): read it **read-only** (write **nothing** inside that project, R10). First check that `routes/api.php` exists (in `laravel-react-ai-kit`, API endpoints are disabled by default until `/api` is run; if `routes/api.php` is absent, stop and ask me to run `/api` in the Laravel project first). Then read:
  - `routes/api.php` (paths, methods, route names as `operationId`, middleware such as `auth:sanctum`, `verified`, `throttle:*`);
  - `config/fortify.php` (`username` and `email` field names, enabled `features`: registration, resetPasswords, emailVerification, twoFactorAuthentication) and `app/Models/User.php` (`MustVerifyEmail`);
  - `app/Http/Requests/**` (validation rules → request fields and types; for `POST /api/v1/auth/register`, `RegisterRequest` only adds `device_name`, so read the actual registration fields from `app/Actions/Fortify/CreateNewUser.php` and `app/Concerns/{ProfileValidationRules,PasswordValidationRules}.php`);
  - `app/Http/Resources/**` (response fields inside `data`), `app/Features/*/Enums/**` (backed PHP enum values), `config/app.php` (`locale`, `supported_locales`), and the `laravel-kit` envelope. A computed value in a Resource whose type cannot be determined with certainty is `x-inferred`.

If the input is missing or unreadable, ask me; do not invent endpoints.

## 2. Save the source
Copy the original input unchanged to `docs/api/sources/<YYYY-MM-DD>-<name>.<ext>` (for a path, write `<YYYY-MM-DD>-<name>.md` with the path, the commit hash if it is a git repository, and the files read). Never edit a saved source.

## 3. Write `docs/api/contract.yaml` (OpenAPI 3.x)
- A stable `operationId` for every operation (Laravel: the route name), request and response schemas per documented status (including 401, 403, 404, 422, 429), required fields, nullability, enum values, `security`, and examples copied from the sources.
- If a contract already exists, **stop and use `.ai/prompts/12-api-sync.md` instead**: this prompt creates the first contract.
- The `servers` entry is documentation; the app never reads it. Do not put the domain anywhere the app reads (R13).
- Mark unconfirmed items `x-inferred: true` and open questions `x-question: "<text>"`. Never silently drop or guess.

## 4. Contract review (gate)
Fill `.ai/templates/contract-review.md` completely and show it to me (also save it as `docs/api/reviews/<YYYY-MM-DD>-<name>.md`): endpoints, the envelope detected (and the `EnvelopeSpec` it needs; compare with `PROJECT.md §8` and `lib/core/api/providers/main_spec.dart`), auth detected (does it map to the core auth module?), inferred fields, open questions. Anything the `EnvelopeSpec` cannot express: stop and propose extending the core in the kit (R11, R27).

⏸ **Stop. Nothing is built on this contract until I approve it** or answer the questions. Inferred fields stay marked until I confirm them. Do not write the lock before approval.

## 5. After approval
1. Apply my answers: remove `x-question` and `x-inferred` only for items I confirmed; fix what I changed.
2. If the envelope or auth style differs from `PROJECT.md §8`, update `main_spec.dart` (a preset or a `const EnvelopeSpec`, no adapter logic) and `PROJECT.md §8` only as I approve.
3. Generate the lock with the tool, never by hand: `dart run tool/contract_lock.dart`, then `dart run tool/contract_lock.dart --check`.
4. Run `flutter test test/core/guards/contract_lock_test.dart`, then the checks of `PROJECT.md §5` (R22); report real output.
5. Update `PROJECT.md §8` (API source) and §10 (contract: last import date, lock current: yes).
6. Bump the version once (PATCH for a contract import that adds no app behavior; `.ai/standards/versioning.md`) and add a `CHANGELOG.md` entry (`### Changed - API contract imported from <source>`).
7. Report using `WORKFLOW.md` Phase 6.2: operations imported, inferred fields still unconfirmed, open questions, lock status. Suggest `/plan-feature` for the first feature.
