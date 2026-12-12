<!-- الاستخدام: عند تحديث وثائق الـ API. يستورد الوثائق الجديدة، ويعرض بالضبط ما اختلف عن العقد المقفول
     والملفات والشاشات المتأثرة، ثم يطبّق بعد موافقتك فقط.
     Claude Code: /api-sync <الوثائق الجديدة: ملف، أو رابط، أو نص ملصوق، أو مسار مشروع Laravel>  —  أدوات أخرى: انسخ واستبدل {{INPUT}}. -->

# Task: Sync the contract with updated API docs (R9, R10)

New docs from me (file, URL, pasted text or a Laravel project path): {{INPUT}}

Read `.ai/RULES.md`, `.ai/WORKFLOW.md`, `.ai/standards/api-contract.md` and `.ai/templates/contract-review.md` first. This is size **M** at least: the review is a gate.

## 0. Safety (read-only until step 4)
- `git ls-files --error-unmatch docs/api/contract.yaml docs/api/contract.lock.json` must succeed (the contract and the lock are tracked); if not, stop.
- `git status --short docs/api` must be clean. Only `docs/api/` is checked, because other work in the tree is not at risk here; note any other uncommitted work to me.
- `git checkout -- docs/api/contract.yaml docs/api/contract.lock.json` is the restore for both a rejection and an interruption.
- `docs/api/contract.yaml` and `docs/api/contract.lock.json` must exist and `dart run tool/contract_lock.dart --check` must pass. If the lock is already out of date, stop: report it, do not mix two problems.

## 1. Import the new docs to a temporary contract
- Save the new input to `docs/api/sources/<YYYY-MM-DD>-<name>.<ext>` (same rules as `.ai/prompts/11-import-api.md`).
- Build the **new contract** from it exactly as the import prompt does (OpenAPI normalize / Postman / free-form with `x-inferred` / Laravel path read-only). Keep the `operationId`s of unchanged operations. Carry over `x-inferred` confirmations already given.
- Work on it as a copy: the lock tool reads `docs/api/contract.yaml` and compares with the existing lock, so put the new contract there **temporarily**; the previous contract is the committed one (restore with `git checkout -- docs/api/contract.yaml docs/api/contract.lock.json`). **Do not write the lock** in this phase. (Until step 4 the contract guard will fail: run only the diff, not the full test suite.)

## 2. Diff
Run `dart run tool/contract_lock.dart --diff` and keep its report. The lock covers only each operation's **method, path, parameters, field types and which are required**: it lists added operations, removed operations, changed field types, and newly required (or no longer required) fields. It does **not** see enum values, descriptions, `x-inferred`/`x-question` markers or status-code-only changes. So also run `git diff -- docs/api/contract.yaml` and review those yourself; list what you find next to the lock report. Both are the base of the review.

## 3. Impact on the app (read-only)
For **each** changed operation:
1. Find the repository methods that cite it: search `lib/` for its operation reference comment (`operationId` or `METHOD /path`), and for removed or renamed operations also by path.
2. Find the DTOs and domain models those methods use (`data/` and `domain/`), and the schemas that changed.
3. Follow the providers that read those repositories to the **screens** and widgets that use them (`presentation/`), and the tests that cover them (`test/`).
4. State the effect: compile error, runtime decode failure, new required request field, removed endpoint still called, behavior change, or no effect.
5. Added operations: say which planned features could use them (do not build anything).

Also check the envelope and auth sections of the new docs against `PROJECT.md §8` and `main_spec.dart`: a changed envelope is a high-risk item.

## 4. Review (gate)
Fill `.ai/templates/contract-review.md` including section 6 (changes against the previous lock, with the affected files from step 3) and the inferred/question tables for new or changed fields. Show it to me and save it as `docs/api/reviews/<YYYY-MM-DD>-<name>.md`.

⏸ **Stop. Do not apply anything before I approve** the contract changes and the proposed code changes (a size M or L plan using `.ai/templates/plan.md` when code must change). If I reject, restore with `git checkout -- docs/api/contract.yaml docs/api/contract.lock.json` and delete the saved source only if I say so.

## 5. After approval - apply
1. Keep the new `docs/api/contract.yaml` (with my answers applied; remove markers only for confirmed items).
2. Update the code the approved plan names, following `.ai/prompts/03-implement.md`: DTOs, mappers, repositories (keep the operation reference comments current), providers, screens, ARB keys in every locale, and the tests with examples taken from the new contract. Update `main_spec.dart` only if I approved a new envelope description. Remove usages of removed operations only with my explicit approval.
3. Regenerate the lock with the tool: `dart run tool/contract_lock.dart`, then `--check`.
4. Run the checks of `PROJECT.md §5` in the order of `WORKFLOW.md` Phase 4 (format, build_runner, gen-l10n, analyze, `flutter test` including the guards) and report real output (R22).
5. Update `PROJECT.md §6` (operations per feature) and §10 (last sync date, lock current: yes).
6. Bump the version once per `.ai/standards/versioning.md` (MINOR if behavior or capability changed, PATCH for a mapping-only change; build +1) and add a `CHANGELOG.md` entry listing the operations affected.
7. Report using `WORKFLOW.md` Phase 6.2: operations added/removed/changed, files changed, inferred fields still unconfirmed, follow-ups.
