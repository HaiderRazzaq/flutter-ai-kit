<!-- الاستخدام: نقل كود قائم إلى المعمارية المعتمدة (ميزة واحدة في كل مرة) أو تقسيم ويدجت/مزوّد كبير.
     Claude Code: /refactor <اسم الميزة أو الملف>  —  أدوات أخرى: انسخ واستبدل {{INPUT}}. -->

# Task: Refactor toward the target architecture

Target:
> {{INPUT}}

Rules: behavior MUST NOT change (R23). Authentication and token code stay as they are unless approved (R16). Core files stay untouched (R27). One feature per step.

1. **Inspect** the target and every reference to it (search class names, route paths, provider names, imports, ARB keys).
2. **Safety net**: list the existing tests that cover the behavior. If coverage is missing, add characterization tests first and run them green **before** moving anything.
3. **Plan** (show me, then ⏸ wait for approval):
   - Files to move/create/modify, old path -> new path.
   - Logic to extract: network calls into `data/` repositories, business rules into `domain/` (R3, R4), providers into `presentation/`, a public `<feature>.dart` (R5).
   - Widgets to split, shared widgets to keep feature-local or move to `core/widgets/` (only if generic, R2).
   - All references to update (imports, `appRoutes`, providers, `PROJECT.md §6/§7`).
   - Verification per step.
4. **After approval**: execute step by step. After each step run `dart run build_runner build --delete-conflicting-outputs`, the related tests, `flutter analyze`, and keep everything green. The guards in `test/core/guards/` must pass.
5. Do not change the contract, config keys or dependencies in a refactor. If you find you need to, stop and re-plan.
6. After each delivered step: bump PATCH in `pubspec.yaml` (build +1) and add a `### Changed` entry to `CHANGELOG.md` (R26).
7. Report what moved, what stayed and why, verification results, `Version: <old> -> <new>`, and update `PROJECT.md §6/§10`.
