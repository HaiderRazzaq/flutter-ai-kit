# Contract Review — <API / provider name> — <YYYY-MM-DD>

> Produced by `/import-api` and `/api-sync` **before** anything is built on the contract. The developer approves it (or answers the questions) at the gate. Inferred fields stay marked `x-inferred: true` until confirmed.

- **Source:** `docs/api/sources/<file>` — OpenAPI | Postman | free-form | Laravel-kit project path (read-only)
- **Contract:** `docs/api/contract.yaml` (OpenAPI 3.x) — lock `docs/api/contract.lock.json` regenerated: yes / no

## 1. Endpoints

| Method | Path | operationId | Summary | Auth | Used by (feature / repository method) |
|---|---|---|---|---|---|
| GET | `/categories` | `categories.index` | List categories | none | `categories` / `CategoryRepository.list` |

## 2. Envelope detected

| Property | Value |
|---|---|
| Kind | `laravel-kit` \| `custom` \| `none` |
| Data path | |
| Message path | |
| Field-errors path | |
| Success rule | HTTP status \| boolean field `<path>` |
| Pagination keys | items / current page / last page / per page / total |
| `EnvelopeSpec` to write | `lib/core/api/providers/<provider>_spec.dart` — preset or custom values |

Shape the spec cannot express: <none | description → stop and propose a core extension (R11)>

## 3. Auth detected

| Property | Value |
|---|---|
| Scheme | bearer token \| cookie \| API key header \| none |
| Endpoints | login, logout, user, register, two-factor, refresh |
| Token lifetime / refresh | |
| Maps to core auth module? | yes (`laravel-kit`) / needs a custom repository / n/a |

## 4. Inferred fields (`x-inferred`)

| Operation | Field | Inferred type | Why inferred | Confirm? |
|---|---|---|---|---|
| | | | e.g. computed value in a Resource, only seen in a Postman example | yes / no / change to `<type>` |

## 5. Open questions (`x-question`)

| # | Operation | Question | Answer |
|---|---|---|---|
| 1 | | | |

## 6. Changes against the previous lock (`/api-sync` only)

| Change | Operation | Detail | Affected files (`lib/`) |
|---|---|---|---|
| Added | | | |
| Removed | | | |
| Field type changed | | | |
| Field became required | | | |

(`dart run tool/contract_lock.dart --diff` is the source of this table.)

## 7. Decision
- [ ] Approved as is
- [ ] Approved after answers to §4–§5
- [ ] Rejected / needs a new source

⏸ **Nothing is built on this contract until it is approved.**
