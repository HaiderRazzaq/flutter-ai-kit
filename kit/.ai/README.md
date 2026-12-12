# `.ai/` — Index

| File / folder | Owner | Purpose |
|---|---|---|
| `PROJECT.md` | **project** ✏️ | Facts and decisions for this project. The only file you edit per project. |
| `decisions/` | **project** ✏️ | ADRs for this project. |
| `RULES.md` | kit | Core rules R1–R28, precedence. Always loaded. |
| `WORKFLOW.md` | kit | Task lifecycle, approval gate, verification, delivery report. |
| `standards/` | kit | Detailed standards per area (architecture, state, networking, api-contract, config, auth, errors-logging, localization, ui, security, testing, packages, git, versioning). |
| `templates/` | kit | Plan, analysis report, ADR, contract review, `config.template.json`, and code skeletons (`templates/code/`). |
| `checklists/` | kit | Review checklist, definition of done. |
| `prompts/` | kit | Task playbooks used by slash commands or copy-paste. |
| `KIT_VERSION` | kit | Version of the kit installed in this project. **Not** the app version. |
| `KIT_CHANGELOG.md` | kit | Kit history with **upgrade notes** per version. Read by `/upgrade-kit`. |
| `templates/PROJECT.template.md` | kit | The kit's current `PROJECT.md` layout. `/upgrade-kit` compares it with this project's `PROJECT.md` to add new sections. |
| `.kit-commands`, `.kit-upgrade-from` | installer | Command manifest, and the kit version before an unprocessed update (deleted by `/upgrade-kit`). |
| `../pubspec.yaml`, `../CHANGELOG.md` | **project** | The app version (`version:`) and its history (R26, `standards/versioning.md`). |
| `../docs/api/` | **project** | `sources/`, `contract.yaml`, `contract.lock.json`: the API contract (R9, R10). |

**Kit-owned** files are replaced on kit update — don't put project-specific content in them. Project overrides go in `PROJECT.md §9` (with the rule ID) and an ADR.

Reading order for an agent: `PROJECT.md` → `RULES.md` → `WORKFLOW.md` → the standard(s) relevant to the task → templates.
