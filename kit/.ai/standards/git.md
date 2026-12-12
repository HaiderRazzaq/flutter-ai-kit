# Git Standard

## Branches
- `main` is always deployable. Work on short-lived branches:
  `feature/<feature>-<short-desc>`, `fix/<short-desc>`, `refactor/<short-desc>`, `chore/<short-desc>`.
- One task per branch. Large (L) tasks: one branch per approved step, or one branch with one commit per step.

## Commits — Conventional Commits, in English
```
<type>(<scope>): <imperative summary, ≤ 72 chars>

<optional body: why, not what>
```
- `type`: `feat`, `fix`, `refactor`, `test`, `docs`, `chore`, `perf`, `style`, `build`, `ci`.
- `scope`: the feature (`orders`, `categories`) or area (`auth`, `api`, `l10n`, `deps`, `config`).
- Examples: `feat(orders): add order list screen`, `fix(auth): ignore a late 401 for a replaced token`, `chore(api): sync contract with 2026-12-20 docs`.
- A refactor commit does not change behavior; don't mix refactor and feature in one commit.

## Versions and tags
- The `version:` line in `pubspec.yaml` and `CHANGELOG.md` are bumped by the task (R26) and committed **in the same commit** as the change they describe.
- Tags use the form `v0.3.0` (the `x.y.z` part of the version, without the build number) and are created only when the developer asks (or `PROJECT.md §11` says every bump).

## Before committing
- Verification from `WORKFLOW.md` Phase 4 passed (or failures documented).
- Version bumped and changelog updated (R26).
- No `config/*.json` with real secrets (there should be none, R14), keystores, `.env` files, debugging `print`s, or generated build output (`build/`, `.dart_tool/`).
- Generated files (`*.g.dart`, `*.freezed.dart`, `lib/core/l10n/generated/`) follow the project's decision recorded in `PROJECT.md §9`: committed, or ignored and regenerated in CI. Never hand-edited (R23).
- `docs/api/contract.yaml`, `contract.lock.json` and the new file in `docs/api/sources/` are committed **together** (R10).
- Only files related to the task.

## AI agents
- Do not commit, push, or open PRs unless the developer asks.
- Never rewrite published history (`push --force` to shared branches) without explicit approval.
