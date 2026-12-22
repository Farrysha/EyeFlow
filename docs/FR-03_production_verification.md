# FR-03 Production Verification — implementation notes

Traceability for SRS v2.0 Section 3.2.3 (Table 3.5), UC-04, UI-06.

## What was added

| File | Role |
|---|---|
| `docs/db/production_verification.sql` | Tables, indexes, RLS policies and the two transactional decision functions |
| `lib/models/models.dart` | `ProductionStatus`, `ProductionLog`, `ConsumptionLine` (appended) |
| `lib/providers/verification_provider.dart` | Loads the queue from `verification_queue`, calls the approve / reject functions, maps errors to the FR-03 messages |
| `lib/pages/verification.dart` | UI-06 — Pending / Verified / Rejected tabs, record detail, approve and reject flows |
| `test/verification_test.dart` | LOGTEST cases for the pure logic |

## Database objects (SRS Table 3.18)

`production_log`, `production_consumption`, `ingredient_batch`, `product_batch`,
`stock_movement_audit`, the read-model view `verification_queue`, plus
`verify_production_log(uuid)` and `reject_production_log(uuid, text)`.

The app reads the queue from `verification_queue`, never from `production_log`
directly. `public.profiles` only lets a user read their own row, so an embedded
join would have hidden the submitting supervisor's name from the verifier. The
view exposes `full_name` alone, returns the consumed ingredient batches as JSON,
and repeats the access rule (own records, or `verification_staff` /
`management`) in its own `WHERE` clause. It runs with owner privileges, which is
the PostgreSQL default — Supabase's linter flags that as a "security definer
view" and the warning is expected; do not set `security_invoker = on` or the
name columns go empty again.

The decision is **not** a client-side `UPDATE`. Both functions are
`SECURITY DEFINER` and do everything in one transaction:

* **Approve** — `status → 'Verified'`, `verified_by` / `verified_at` stamped,
  a `product_batch` row created (BR-01: finished goods are committed only on
  approval), and one `stock_movement_audit` row per consumption and wastage
  (NFR-05).
* **Reject** — `status → 'Rejected'` with the reason, the provisional
  deductions put back on `ingredient_batch.qty_remaining`, and a `Reversal`
  audit row for each (BR-06: history is never deleted).

`SELECT ... FOR UPDATE` locks the row, so two verifiers acting at the same time
cannot both action it — the second gets `ALREADY_ACTIONED` (NFR-01).

## Acceptance criteria → where they are met

| AC | Where |
|---|---|
| AC-01 approve sets `Verified`, commits movements, records verifier + timestamp | `verify_production_log` + `VerificationProvider.approve` |
| AC-02 reject sets `Rejected`, reverses stock, returns the record with the reason | `reject_production_log` + `VerificationProvider.reject` |

Exception flows from Table 3.5:

| Flow | Handling |
|---|---|
| Rejection without a reason | Blocked in the dialog (`validateRejectionReason`) and again by `REASON_REQUIRED` in the database |
| Record already actioned | `ALREADY_ACTIONED` → "This record has already been verified. Refreshing the list." and the queue reloads |
| Unauthorised role | `Feature.verification` gate in the UI, `FORBIDDEN_ROLE` in the function, RLS on the table |
| Network error | "Unable to submit your decision. Please try again when the connection returns." |

## Setup

1. Run `docs/db/production_verification.sql` in the Supabase SQL editor.
2. Give the verifier's row in `profiles` the role `verification_staff`.
3. Run the app with the usual defines:
   `flutter run --dart-define=SUPABASE_URL=... --dart-define=SUPABASE_PUBLISHABLE_KEY=...`
4. For a demo queue, uncomment the seed block at the end of the SQL file.

## Known gap

UI-04 (FR-02) still submits with a local `TODO` instead of inserting into
`production_log` / `production_consumption`, so the live queue stays empty until
that insert is wired up. The seed block covers it for testing in the meantime.

## SRS change to raise (Section 4.4)

`stock_movement_audit.movement_type` needs a `Reversal` value in addition to the
list in Table 3.18, because rejection must undo provisional movements without
deleting audit history (BR-06).
