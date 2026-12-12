<!-- الاستخدام: عند وجود خطأ أو سلوك غير صحيح.
     Claude Code: /fix-bug <الوصف + خطوات إعادة الإنتاج + رسالة الخطأ>  —  أدوات أخرى: انسخ واستبدل {{INPUT}}. -->

# Task: Fix a bug

Bug report:
> {{INPUT}}

Follow `.ai/RULES.md`. Work systematically, no guess-fixes:

1. **Reproduce**: identify the exact screen, provider, repository call and the conditions. Read the console/log output and stack trace if available.
2. **Write a failing test** that reproduces the bug (repository, provider, domain or widget test, per `.ai/standards/testing.md`).
3. **Find the root cause** and explain it in 2-4 sentences with `file:line` references. Distinguish the cause from the symptom. If the cause is the API's behavior, compare it with `docs/api/contract.yaml`; a mismatch means the contract or the backend is wrong: stop and report (fixes to the contract go through `/api-sync`, R10).
4. **Fix** at the right layer (business rule: `domain/`; mapping: `data/`; state: provider; display: widget). Minimal change; no unrelated refactors.
5. If the fix needs a contract, auth, config or native change, or touches another feature, stop and present a mini-plan first (it is size M).
6. **Verify** in the order of `WORKFLOW.md` Phase 4: the new test passes, the full suite and the guards pass, `flutter analyze` is clean. Report the real output.
7. **Version**: bump PATCH in `pubspec.yaml` (build +1) and add a `### Fixed` entry to `CHANGELOG.md` (R26).
8. Report: root cause, fix, test added, verification output, `Version: <old> -> <new>`, and any related risk elsewhere.
