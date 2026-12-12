# Development Workflow

Every task follows the same lifecycle. The size of the task decides how heavy each phase is — not whether it happens.

```
 0 Classify ─► 1 Inspect ─► 2 Plan ─► [GATE: approval] ─► 3 Implement ─► 4 Verify ─► 5 Review ─► 6 Deliver
```

---

## Phase 0 — Classify

Decide the **type** and **size** before touching anything.

| Type | Examples | Prompt |
|---|---|---|
| `setup` | New project: detect versions, install mandatory packages, apply the core, create `config/`, fill `PROJECT.md` | `prompts/08-setup-project.md` |
| `reconcile` | Compare an existing Flutter project with the kit (adopt / align / exception) | `prompts/09-reconcile-kit.md` |
| `upgrade` | After `install.sh --update`: apply what the new kit version asks of the project | `prompts/10-upgrade-kit.md` |
| `import-api` | Turn API docs (OpenAPI, Postman, free-form, a Laravel-kit backend path) into `docs/api/contract.yaml` | `prompts/11-import-api.md` |
| `api-sync` | New API docs arrived: diff against the lock, list affected files, apply | `prompts/12-api-sync.md` |
| `analysis` | Audit the project, map features | `prompts/01-analyze-project.md` |
| `feature` | New feature, new screen, new business rule | `prompts/02-plan-feature.md` → `03-implement.md` |
| `bugfix` | Wrong behavior, failing test | `prompts/04-fix-bug.md` |
| `refactor` | Move code into features, split a big widget | `prompts/05-refactor.md` |
| `review` | Review a diff / branch | `prompts/06-review.md` |
| `chore` | Dependency bump, config, docs | — |

| Size | Definition | Plan required? |
|---|---|---|
| **S** | ≤ 3 files, one layer, no contract/auth/config change | No — state a 3-line intent, then implement |
| **M** | One feature, several layers, or a new endpoint from the contract | **Yes** — written plan, wait for approval |
| **L** | Multiple features, new module, restructuring, a contract update touching many screens | **Yes** — plan split into incremental steps, approve each step |

**Always treat as at least M (plan + approval)**, regardless of file count:
- Any contract change (`/import-api`, `/api-sync`, hand edits to `docs/api/`).
- Auth, tokens, sessions, redirects, or anything touching secure storage.
- New packages (R20) — except the pre-approved mandatory ones.
- A new cross-feature dependency (`PROJECT.md §7`).
- Config key changes (`config/*.json`, `external_urls.dart`, `AppConfig` patterns).
- Native file changes (`android/`, `ios/`, `windows/`, `macos/`, `linux/`, manifests, entitlements).

## Phase 1 — Inspect

1. Read `.ai/PROJECT.md`. If §3–§5 are empty or older than `pubspec.lock`, detect them first (R1).
2. Read `docs/api/contract.yaml` for every endpoint the task touches, and check the lock is current (`dart run tool/contract_lock.dart --check`). **If an endpoint or field is not in the contract, stop and ask (R9)** — never guess.
3. Read the code you will touch **and** its callers. Find an existing example of the same pattern in the project and follow it.
4. Check the feature's current providers, routes (`appRoutes`), l10n keys (`lib/core/l10n/arb/`), and existing tests.
5. For any package or SDK API you are not sure about, use the Dart/Flutter MCP tools (`dart mcp-server`, when available) or read the installed version's documentation (`pub.dev` page for the version in `pubspec.lock`) instead of recalling from memory.

Do not plan from assumptions. If something is unclear in the business rules, list it as a question.

## Phase 2 — Plan

Use `.ai/templates/plan.md`. A plan MUST state:
- Goal and acceptance criteria (observable behavior).
- Target feature (existing or new) and why.
- Contract operations used (`operationId` or `METHOD /path`), including any `x-inferred` fields involved.
- Files to create / modify — by layer, with paths.
- Providers and their state (loading, error, empty, data), navigation (routes, redirects), l10n keys.
- Cross-feature imports and whether they are allowed by `PROJECT.md §7`.
- Config, native or dependency changes (R15, R20).
- Tests to add.
- Expected version bump (MINOR / PATCH, build +1) per `standards/versioning.md`.
- Risks, open questions, and rule IDs you are deliberately relaxing (with reason).

### 🚦 GATE — Approval

For **M/L** tasks: present the plan and **stop**. Do not write code until the developer approves.
For **L** tasks: also agree on the step order; deliver step by step.
For `import-api` / `api-sync`: the contract review (`templates/contract-review.md`) is a gate of its own — nothing is built on the contract until the developer approves it, and inferred fields stay marked until confirmed.

## Phase 3 — Implement

Build inside-out so each layer can be tested before the next depends on it:

```
contract → DTO (data) → domain model → repository (interface + impl) → provider
        → widgets → screen → route → l10n strings → tests
        (or write tests first — TDD is encouraged)
```

Rules while implementing:
- Copy the skeletons in `.ai/templates/code/` and adapt them to project conventions.
- Small, coherent steps. After each step, run the narrowest relevant check (e.g. `flutter test <path>`).
- Run code generation after changing annotated files: `dart run build_runner build --delete-conflicting-outputs`; run `flutter gen-l10n` after changing ARB files. Never edit generated files (R23).
- Every repository method gets its operation reference comment (R9). Every visible string gets an ARB key in every locale (R18).
- Do not refactor unrelated code. Note it under "Follow-ups" instead.
- If you discover the plan is wrong, stop, explain, and re-plan — do not silently diverge.

## Phase 4 — Verify

Run the commands from `PROJECT.md §5`, in this order, and fix what you broke:

1. Format check: `dart format --output=none --set-exit-if-changed lib test tool`
2. Code generation: `dart run build_runner build --delete-conflicting-outputs`
3. Localization (when ARB files changed): `flutter gen-l10n`
4. `flutter analyze`
5. Tests: the narrowest first (`flutter test <path>`), then the full suite (`flutter test`), which includes the guards in `test/core/guards/`
6. Contract tasks: `dart run tool/contract_lock.dart --diff` (review) and the lock guard
7. Config, native or build-affecting changes: a debug build for Android (`flutter build apk --debug --dart-define-from-file=config/dev.json`) and for the desktop OS of the current machine; if the approved plan covers deep-link or native changes, run `dart run tool/sync_native_config.dart --config config/prod.json` first (it edits native files, so it is not a generic verify step)
8. Anything that cannot be built on this machine (iOS on Windows, desktop of another OS) is reported as **not run**, with the reason

(Defaults. If `PROJECT.md §5` differs, use its commands.)

Report the **actual result** of each. If a command cannot run, say exactly which one and why — never write "all tests pass" without having run them (R22).

## Phase 5 — Review

Self-review the diff with `.ai/checklists/review.md`, then confirm `.ai/checklists/definition-of-done.md`.

## Phase 6 — Deliver

### 6.1 Bump the app version (R26)
If the task changed any system file, follow `.ai/standards/versioning.md`. Bump `version:` in `pubspec.yaml` exactly once (MINOR for features/behavior changes, PATCH for fixes/refactors/tweaks/deps/docs; the build number after `+` always goes up by one) and add the entry at the top of `CHANGELOG.md`. Skip this only when no system file changed, or when the developer explicitly said no bump. Never touch `.ai/KIT_VERSION`.

### 6.2 Report
Reply with this report:

```markdown
## Summary
<1–3 sentences: what changed and why>

## Version
0.1.0+1 → 0.2.0+2 (<minor|patch> — <reason>)   |   no bump (<reason>)

## Changes
| Layer | File | Change |
|---|---|---|

## Verification
| Check | Command | Result |
|---|---|---|

## Contract impact
<Endpoints used (operationId or METHOD /path). Contract changed yes/no. Lock changed yes/no. Inferred fields still unconfirmed.>

## Decisions & deviations
<Any rule relaxed (rule ID + reason). Any ADR written.>

## Follow-ups
<Out-of-scope issues found, tech debt, open questions>
```

Then update project memory when relevant:
- New feature → `PROJECT.md §6`.
- New allowed cross-feature direction → `PROJECT.md §7` (only after approval).
- New package → `PROJECT.md §3` (only after approval).
- Significant architectural choice → new ADR in `.ai/decisions/`.

---

## Stop and ask — always

Stop and ask the developer before you:
- Use an endpoint, field, enum value or status code that is not in the contract (R9).
- Change the contract, the lock, or an `EnvelopeSpec` (R10, R11).
- Touch authentication, token storage, sessions or redirects (R16).
- Add a package or a native/platform integration (R20).
- Add or change a `config/` key, a URL pattern, or anything about the domain (R13, R15).
- Introduce a new cross-feature dependency (R5).
- Edit a core file instead of using its extension point (R27).
- Make a business-rule assumption you cannot verify in the contract, code or tests.
- Need to change more than the agreed scope.

## Working with an existing (non-kit) project

Do not refactor everything at once. Run the analysis prompt first, agree on the migration phases, and move **one feature per step**, keeping the app green after each step. New features are built in the target structure immediately; old code moves only when it is touched or scheduled.
