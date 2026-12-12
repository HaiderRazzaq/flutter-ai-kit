<!-- الاستخدام: مراجعة تغييرات (diff)، أو فرع، أو ملفات محددة.
     Claude Code: /review-code <اسم الفرع أو الملفات، أو فارغ للتغييرات الحالية>  —  أدوات أخرى: انسخ النص. -->

# Task: Review code

Scope: {{INPUT}} (if empty: the current uncommitted changes - `git diff` and `git diff --staged`; for a branch: `git diff main...HEAD`).

Review against `.ai/checklists/review.md`, `.ai/RULES.md`, and the relevant `.ai/standards/*`.

Output:
1. **Verdict**: approve / approve with changes / request changes.
2. **Findings** sorted by severity, each as:
   `[blocker|major|minor|nit] path:line - problem - rule ID - suggested fix`
3. **Missing tests** (specific cases).
4. **What is good** (brief).

Always check: operation references and contract conformance (R9), contract or lock edited outside `/import-api` / `/api-sync` (blocker, R10), response-shape logic outside `EnvelopeSpec` (R11), URL or domain literals outside `lib/core/config/` (R13), secrets or tokens in code, config or logs (R14, R16), personal data in error reports (R19), strings missing from any ARB file or hard-coded left/right (R18), core files edited (R27), version bump and changelog (R26).

Verify each finding by reading the actual code, no speculative findings. Do not modify files unless I ask you to apply the fixes.
