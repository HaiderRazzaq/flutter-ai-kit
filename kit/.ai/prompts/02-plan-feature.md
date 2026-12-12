<!-- الاستخدام: عند طلب ميزة جديدة أو تعديل سلوك. ينتج خطة فقط وينتظر موافقتك.
     Claude Code: /plan-feature <وصف الميزة>  —  أدوات أخرى: انسخ واستبدل {{INPUT}}. -->

# Task: Plan a feature

Follow `.ai/RULES.md` and `.ai/WORKFLOW.md` (phases 0-2).

Feature request:
> {{INPUT}}

Steps:
1. **Classify** type and size (S/M/L) and say why.
2. **Inspect**: read `.ai/PROJECT.md`, find the existing feature this belongs to (or justify a new one), read the related code, routes (`appRoutes`), providers, ARB keys and tests. Find an existing implementation in this project to use as the pattern.
3. **Check the contract first (R9).** Read `docs/api/contract.yaml` and list every operation the feature needs (`operationId` or `METHOD /path`), with the fields, enum values and status codes it uses. Mark any `x-inferred` or `x-question` item involved.
   - **Refuse to plan an endpoint that is not in the contract.** Do not invent it, do not assume it. Report the missing operations and stop: the way forward is `/import-api` (new docs) or `/api-sync` (updated docs), after which planning continues.
   - Confirm the lock is current: `dart run tool/contract_lock.dart --check`.
4. **Clarify**: if business rules are ambiguous (who can do it, limits, what happens on failure), list numbered questions. Ask them before planning if the answers change the design.
5. **Plan** using `.ai/templates/plan.md`: acceptance criteria, **contract operations used** (section 4 of the template), files by layer with exact paths, providers and their states (loading, error, empty, data), routes and redirects, l10n keys for every locale, config/native/package changes, cross-feature imports (check `PROJECT.md §7`), tests, expected version bump, risks, and any rule relaxed (with its ID).
6. Auth screens, token handling and redirects follow `.ai/standards/auth.md` (R16); they are size M or larger.

If the task is size S: give a 3-line intent (still listing the operations used) and proceed to `.ai/prompts/03-implement.md`.
Otherwise: ⏸ stop after the plan and wait for my approval.
