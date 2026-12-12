<!-- الاستخدام: بعد تحديث الحزمة في مشروع قائم بالأمر: bash install.sh /path/to/project --update
     يقرأ ما تغيّر بين الإصدار القديم والجديد للحزمة، ويضيف الأقسام الجديدة إلى PROJECT.md دون المساس بقيمك،
     ويعرض كل التزام جديد أو تحديث في القوالب كبند تختار تطبيقه أو تأجيله. لا يغيّر شيئًا قبل موافقتك.
     Claude Code: /upgrade-kit  —  أدوات أخرى: انسخ النص. -->

# Task: Upgrade this project to the installed kit version (report first, change nothing)

Notes from me (may be empty): {{INPUT}}

The kit files in `.ai/` were just refreshed by `install.sh --update`. That refresh changed **no project code**. This task finds out what the new kit version asks of this project, and applies only what I approve.

Read `.ai/RULES.md`, `.ai/WORKFLOW.md`, and `.ai/KIT_CHANGELOG.md` first.

## Phase 0 - Safety and versions (read-only)

- `git status` should be clean except for the kit refresh itself (`.ai/`, `.claude/commands/`, `AGENTS.md`, `CLAUDE.md`). If anything else is uncommitted, stop and tell me.
- **New version:** `.ai/KIT_VERSION`.
- **Old version**, in this order:
  1. `.ai/.kit-upgrade-from` (written by `install.sh --update`; it keeps the oldest version not yet processed).
  2. If it is missing: the previous value of `.ai/KIT_VERSION` in git history (`git log -p --follow -- .ai/KIT_VERSION`).
  3. If still unknown: the "Kit" line in `PROJECT.md §10`. Otherwise ask me.
- If old = new: say there is nothing to upgrade and stop.
- **Do not modify any file** in phases 0-3.

## Phase 1 - What changed

From `.ai/KIT_CHANGELOG.md`, take every release **after** the old version up to **and including** the new one. For each release, read its **Upgrade notes** first (they list what existing projects need to do), then the rest of the entry for context.

Turn the changes into items. Group them by kind:

| Kind | Meaning | Example |
|---|---|---|
| **K - Kit only** | Already applied by the file refresh. No project action. | New prompt, rewritten standard text, README |
| **P - Project profile** | `PROJECT.md` needs a new section, row, or field | New §8 row for a module |
| **C - Project change** | Code, config, packages or tests must change for the project to comply (including core/guard updates in `.ai/templates/code/`) | An updated core file, a new guard in `templates/code/guards.md`, a new config key |
| **N - New-work rule** | Applies to work done from now on; existing code is checked when touched | A new rule ID or standard requirement |

Ignore changes to kit-maintenance files (`install.sh` internals, `KIT_CHANGELOG.md` itself) unless the upgrade notes say otherwise.

## Phase 2 - Inspect the project against each item

For every **P**, **C** and **N** item, check the project's current state with evidence (`file:line`, command output). An item is **already satisfied** if the project complies.

**`PROJECT.md` comparison:** compare `.ai/PROJECT.md` (the project's own file) with `.ai/templates/PROJECT.template.md` (the kit's current layout). List sections, table rows and fields that exist in the template but not in the project file. Never treat a filled project value as a difference: only **missing structure** counts. Propose the value for each missing row: a detected value when you can verify it, otherwise the template placeholder.

**Core & guard updates (`C` items referencing `.ai/templates/code/`):** compare the project's existing files in `lib/core/**`, `lib/app/**`, `test/core/guards/**`, and `tool/**` against the updated skeletons in `.ai/templates/code/` (accounting for the project's Dart package name and documented extension points: `main_spec.dart`, `external_urls.dart`, `AppConfig` URL patterns, `appRoutes` in `router.dart`, `module_overrides.dart`, `bootstrap_hooks.dart`). Show a targeted diff so project customizations are preserved, never overwritten blindly.

For **N** items, run the matching check on the existing code so I know the size of the gap (a short list of gaps per feature, not a full audit).

## Phase 3 - Upgrade report, then STOP

```markdown
## Kit upgrade: v<old> -> v<new>

### Kit-only changes (no action)
- <one line each>

### Project profile (`PROJECT.md`)
| # | Section | Missing row / field | Proposed value | Source |
|---|---|---|---|---|

### Project changes
| # | Item | Rule | Current state (evidence) | What would change | Risk | Recommendation |
|---|---|---|---|---|---|---|

### New-work rules
| # | Rule | What it asks | Gaps found in existing code | Recommendation |
|---|---|---|---|---|

### Open questions
```

Recommendation is one of:
- **Apply now** - low risk, needed for compliance.
- **Defer** - record it as an open task in `PROJECT.md §10` and apply later.
- **Exception** - the project keeps its own way: `PROJECT.md §9` + an ADR.
- **N/A** - the condition does not apply (e.g. a change for a disabled module). Record it in the matching `PROJECT.md` row.

⏸ **Stop and wait for my decision on every item.** I may answer per item (`1 apply, 2 defer, 3 exception`).

## Phase 4 - After my decisions

1. **`PROJECT.md` first:** add the missing sections, rows and fields with the approved values. Keep every existing value, comment and order. Never delete a project row because the template no longer has it: list it under open questions instead.
2. **Apply-now project changes**, one item at a time, each following its own standard or template (e.g. `.ai/standards/config.md` for a config key, `.ai/templates/code/` for a core or guard update). Items of size **M** or bigger get a short plan in the report and need my approval, as `WORKFLOW.md` requires. After each item run its verification and keep the app green.
3. **Deferred items:** add them under `PROJECT.md §10` -> "Open migration tasks", one line each with the rule ID.
4. **Exceptions:** `PROJECT.md §9` + an ADR in `.ai/decisions/`.
5. **Record the upgrade** in `PROJECT.md §10`: `- **Kit:** v<new>, upgraded YYYY-MM-DD (from v<old>). Deferred: <rule IDs or "none">.` Replace the previous Kit line if there is one.
6. Delete `.ai/.kit-upgrade-from`.

Never change real config values, never overwrite project edits without approval, never touch the contract or its lock here. If an applied item needs any of those, stop and ask.

## Phase 5 - Verify and deliver

- Run the verification commands in `PROJECT.md §5` if any code, config, package or test changed. Report real output (R22), and what could not run on this machine.
- Bump the app version once in `pubspec.yaml`: **PATCH** if only `PROJECT.md`, config, tooling or a core refresh without behavior change; **MINOR** if behavior changed. Add a `CHANGELOG.md` entry (`### Changed - AI kit upgraded to v<new>`, plus each applied item). Never touch `.ai/KIT_VERSION`.
- Report in the `WORKFLOW.md` Phase 6.2 format, with three extra lines: `Kit: v<old> -> v<new>`, `Applied: ...`, `Deferred: ...`.
