# System Versioning Standard (R26)

The version belongs to **the app being built**. Every task that modifies the system raises it, so the history tells anyone what changed and when.

## 1. Two versions — don't confuse them

| | App version | Kit version |
|---|---|---|
| What | The application | The AI kit files in `.ai/` |
| Where | **`version:` in `pubspec.yaml`** | `.ai/KIT_VERSION` |
| Bumped by | Every task that modifies the system (this standard) | Only when the kit itself is updated (`install.sh --update`) |

Project tasks **never** touch `.ai/KIT_VERSION`.

## 2. Source of truth and format

- `pubspec.yaml` → `version: x.y.z+build`, e.g. `0.3.1+7`. There is no `VERSION` file.
- `x.y.z` is Semantic Versioning, staying in `0.x.y` until the developer declares the first stable release. `+build` is the build number used by the stores.
- Display form (UI, reports, tags): `0.3.1` (and `+7` where a build number matters).
- **Baseline: `0.1.0+1`**, set by `/setup-project` (or the existing project's version found by `/analyze`).
- Do not copy the number elsewhere (not in `PROJECT.md`, not hard-coded in Dart). Code that must show it reads it through the platform (`package_info_plus` is **not** pre-approved: R20).

## 3. When to bump

| Situation | Bump? |
|---|---|
| Task changes **any tracked file of the project**: code, tests, config, native files, contract, dependencies, docs, `.ai/PROJECT.md`, `AGENTS.md`, `CLAUDE.md` | **Yes — exactly once per task** |
| Analysis, review, answering questions, plans — no file changed | No |
| Only a local, untracked file changed (a real `config/*.json` that is gitignored) | No |
| Installing or refreshing the kit itself | No |
| A large (L) task delivered in approved steps | Once per delivered step |
| The developer says "no version bump" | No — say so in the report |

## 4. Which part to bump (pre-1.0)

| Change | Bump | Example |
|---|---|---|
| New feature, screen, endpoint use, business rule | **MINOR** | `0.2.4+9 → 0.3.0+10` |
| Behavior change visible to users, or a breaking change | **MINOR** | |
| Contract update that adds capability used by the app | **MINOR** | |
| Bug fix | **PATCH** | `0.3.0+10 → 0.3.1+11` |
| Refactor without behavior change, UI tweak, text/translation change | **PATCH** | |
| Dependency update, config change, tests, docs, kit/project-profile updates | **PATCH** | |
| First stable release `1.0.0` or any MAJOR | **Only on the developer's explicit decision** | |

A MINOR bump resets PATCH to `0`. If a task mixes kinds, use the highest one. **The build number after `+` always goes up by exactly one**, whatever part changed.

## 5. Procedure (part of `WORKFLOW.md` Phase 6)

1. Read the current `version:` in `pubspec.yaml`.
2. Pick the bump per section 4 and compute the next `x.y.z+build`.
3. Write it to `pubspec.yaml`.
4. Add an entry **at the top** of `CHANGELOG.md` (below). Use the delivery date.
5. Report it: `Version: 0.2.0+2 → 0.3.0+3 (minor — orders list screen)`.
6. If asked to commit: `pubspec.yaml` and `CHANGELOG.md` go in the **same commit** as the change. Tag `v0.3.0` only if asked.

## 6. `CHANGELOG.md` (Keep a Changelog)

```markdown
## [0.3.0+3] - 2026-11-23
### Added
- Orders: list screen with pagination and pull-to-refresh.

### Fixed
- Auth: a late 401 no longer signs out a newer session.
```

Sections, in this order: `Added`, `Changed`, `Deprecated`, `Removed`, `Fixed`, `Security`. Write for a human reader: prefix with the feature name, describe the effect, not the files. Never rewrite past entries (except typos). Contract updates are listed as `Changed` with the operations affected.

## 7. Rules

- Never decrease, reuse or skip a version or build number.
- One task → one bump. Not per file, not per commit inside a task.
- Parallel branches: on merge, the merged work takes the next version after the highest on `main`; renumber your entry.
- An existing project with its own version (found by `/analyze` in `pubspec.yaml` or git tags): continue from it if it is SemVer; otherwise ask before adopting the baseline.
- Store releases need the build number to be higher than any build already uploaded; if the stores moved ahead, raise `+build` only after asking, and note it in the changelog.
