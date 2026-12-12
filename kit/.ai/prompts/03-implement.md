<!-- الاستخدام: بعد موافقتك على الخطة. ينفّذ ويتحقق ويسلّم التقرير.
     Claude Code: /implement <ملاحظات أو "موافق">  —  أدوات أخرى: انسخ النص. -->

# Task: Implement the approved plan

Implement the plan I approved in this conversation (or the plan referenced here: {{INPUT}}).

Follow `.ai/WORKFLOW.md` phases 3-6:

1. Implement in the inside-out order: contract check (`dart run tool/contract_lock.dart --check`), DTO (`data/`), domain model, repository interface and implementation, repository provider, feature providers, widgets, screen, route registered through `appRoutes`, l10n strings in every ARB file, tests. TDD is welcome.
2. Use `.ai/templates/code/feature.md` and `.ai/templates/code/tests.md` as skeletons, adapted to the project's versions and conventions (`PROJECT.md §3-§4`).
3. Every repository method carries the operation reference comment (R9). If you need an endpoint or field that is not in `docs/api/contract.yaml`, **stop and ask**. Never edit the contract or the lock here (R10).
4. After each layer run the narrowest relevant check. After editing annotated files run `dart run build_runner build --delete-conflicting-outputs`; after ARB changes `flutter gen-l10n`. Never edit generated files (R23).
5. Do not touch unrelated code or core files (R23, R27); note issues under Follow-ups. If the plan turns out wrong, stop and explain before diverging.
6. Verify with every command in `PROJECT.md §5`, in the order of `WORKFLOW.md` Phase 4, and report the real results (R22). Say exactly which builds could not run on this machine.
7. Self-review with `.ai/checklists/review.md`; confirm `.ai/checklists/definition-of-done.md`.
8. Bump the version once in `pubspec.yaml` (`x.y.z+build`, MINOR or PATCH, build +1) and add the `CHANGELOG.md` entry, per `.ai/standards/versioning.md` (R26). Never touch `.ai/KIT_VERSION`.
9. Deliver using the report format in `WORKFLOW.md` Phase 6.2 (including the Version and Contract impact sections), and propose updates to `PROJECT.md §6/§7` and any ADR.

Do not commit or push unless I ask.
