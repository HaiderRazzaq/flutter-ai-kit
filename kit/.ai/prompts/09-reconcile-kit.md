<!-- الاستخدام: في مشروع Flutter قائم بنيت فيه أشياء تراها صحيحة، قبل أو بعد تثبيت الحزمة.
     يقارن ما في المشروع بما تنص عليه الحزمة، ويقترح لكل بند: تبنّيه في الحزمة، أو مواءمة المشروع، أو تسجيل استثناء.
     Claude Code: /reconcile-kit <ملاحظات>  —  قبل التثبيت: انسخ النص وضع مسار الحزمة الصحيح. -->

# Task: Reconcile this project with the AI kit (compare first, change nothing)

Notes from me (may be empty): {{INPUT}}

## Context
- The kit's **master source** is at `./flutter-ai-kit/` (`kit/` = files installed into projects, `install.sh`, `KIT_CHANGELOG.md`). If the kit is already installed, the project copy is in `./.ai/`.
- I built things in this project that **I consider correct**. Do not assume the kit is right and the project wrong. Compare on merit.

## Phase 0 - Safety (read-only)
- `git status` must be clean, **ignoring the untracked `flutter-ai-kit/` folder itself** (the kit I just placed here). If anything else is uncommitted, stop and tell me.
- **Do not modify any file** in phases 0-3.

## Phase 1 - Read the kit
Read from the master source (or `./.ai/` if already installed): `kit/AGENTS.md`, `kit/.ai/RULES.md`, `kit/.ai/WORKFLOW.md`, all of `kit/.ai/standards/`, `kit/.ai/PROJECT.md`, `kit/.ai/templates/config.template.json`, `kit/.ai/templates/code/` (`core.md`, `auth.md`, `logging.md`, `security.md`, `guards.md`), `kit/.ai/prompts/08-setup-project.md`, and `install.sh`.

## Phase 2 - Inspect the project
Use real commands (`flutter --version`, `flutter analyze`, `flutter test`, `flutter pub deps`) and report their output.

**A. Stack and structure**: Flutter/Dart versions, state management (Riverpod? generated? legacy providers? other, R7), routing (`go_router`? `Navigator`?, R8), HTTP (`dio`, `http`, other) and where it is called from (R3), models (`freezed`/`json_serializable` or hand-written), folder structure against the feature-first layout (R2, R4, R5).

**B. Core overlap** - for each kit core area (`.ai/templates/code/`), say whether the project has its own version, and how it behaves:
- config and domain: how URLs and environments are set (`--dart-define`, flavors, `.env`, hard-coded), URL literals in `lib/` (R13), config files and their keys (R15).
- networking: the HTTP client, interceptors, timeouts, how responses and errors are unwrapped (R11, R12) and whether the shape can be described by an `EnvelopeSpec`.
- auth: token storage (R16), the interceptor, 401 handling and redirects (`.ai/templates/code/auth.md`).
- error reporting: Sentry or Crashlytics or none, personal data and stack-frame scrubbing in reports (R19, `.ai/templates/code/logging.md`).
- localization: `gen-l10n` or other, locales, RTL (R18).
- shared widgets for loading/error/empty.
- tests: what exists, mocking library, coverage of repositories, providers and rules (R24), and whether architecture guards (`test/core/guards/`, `.ai/templates/code/guards.md`) exist.
- native config: deep links, certificate pinning, flavors, entitlements (`.ai/templates/code/security.md`).

**C. API contract**: does `docs/api/contract.yaml` exist? If not, is there an OpenAPI/Postman/docs source or a Laravel project path to import with `/import-api`? List the endpoints the code actually calls (search the HTTP client usage) so they can be compared with the contract later.

**D. Everything else the kit covers**: dependencies against `standards/packages.md` (R20), versioning and changelog (R26), analysis options (R17), `PROJECT.md` and `.ai/` collisions (existing `AGENTS.md`/`CLAUDE.md`, `.claude/commands/` with the same names, existing `lib/core/` or `lib/app/` files).

## Phase 3 - Comparison report, then STOP
For each item, one row:

| # | Area | In the project (file:line) | In the kit | Assessment (which is better and why; risks) | Recommendation |
|---|---|---|---|---|---|

Recommendation is one of:
- **A - Adopt into the kit:** the project's way is better or equal and should become the standard for **all future projects**. Name the kit files to update (standards, rules, `templates/code/*.md`).
- **B - Align the project:** the kit's way is better. Describe the change, its risk, and the tests.
- **C - Project exception:** both are valid. Keep the project's way, record it in `PROJECT.md §9` + an ADR (`.ai/templates/adr.md`).

Also list: collision findings (what `install.sh` would skip, append or add, and any existing `lib/main.dart`, `analysis_options.yaml` or `lib/core/` files that would need merging), and open questions.

⏸ **Stop and wait for my decision on every row.** Do not change anything yet.

## Phase 4 - After my decisions
1. **A items:** update the master kit under `flutter-ai-kit/kit/...` (standards, templates, `templates/code/*.md`) so future projects get the project's approach. Bump `kit/.ai/KIT_VERSION` and add an entry to `flutter-ai-kit/KIT_CHANGELOG.md`.
2. **Install or refresh the kit:** `bash flutter-ai-kit/install.sh .` (first time) or `bash flutter-ai-kit/install.sh . --update`. Confirm existing `AGENTS.md`/`CLAUDE.md` content is preserved.
3. **B items:** implement them in the project from `.ai/templates/code/` and `WORKFLOW.md`, with tests, **one feature or module per step**. **Never overwrite existing project files or move features without my explicit approval** of that step; new features are built in the target structure.
4. **C items:** write `PROJECT.md §9` + ADRs in `.ai/decisions/`.
5. Create `config/` (`dev`, `staging`, `prod` + examples from `.ai/templates/config.template.json`) when missing, **without changing how the running app finds its backend until I approve the switch**; import the API docs with `/import-api` when I want the contract.
6. Fill `PROJECT.md` (existing project mode: keep current values; the version continues from the existing one if it is SemVer, per `standards/versioning.md`).
7. Add `/flutter-ai-kit/` to the project's `.gitignore` so the master kit is not committed with the project. Remind me that if A items changed the master kit, it is now **the** kit for all my other projects and must be moved out of this project (ideally into its own Git repository) or the changes will be lost.

## Phase 5 - Verify and deliver
- Run the `PROJECT.md §5` commands (format, build_runner, gen-l10n, analyze, tests incl. guards, `dart run tool/contract_lock.dart --check` when a contract exists, debug builds that can run here). Report real output (R22) and what could not run.
- Bump the **project** version (PATCH, or MINOR if behavior changed) + `CHANGELOG.md` (R26). Report in the `WORKFLOW.md` Phase 6.2 format, with a separate list of kit changes (`KIT_VERSION` old -> new).
