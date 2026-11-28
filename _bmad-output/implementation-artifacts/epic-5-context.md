# Epic 5 Context: Payment Processing, Fixed-Point Ledgers & Receipt Snapshots

<!-- Compiled from planning artifacts. Edit freely. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Epic 5 closes the counter transaction lifecycle: staff record partial payments and full settlements with overpayment protection; balances use exact integer minor units under a double-entry ledger formula in atomic ACID transactions; every confirmed payment yields an immutable receipt snapshot; erroneous payment entries are corrected via request → Shop Owner approval with compensating entries; staff-proposed balance adjustments use pending any-user approval. Financial accuracy and untamperable audit are the trust promise; Epics 6 and 7 read this ledger.

## Stories

- Story 5.1: Payment Submission, Anti-Overpayment Validation & Settlement Transition
- Story 5.2: Double-Entry Ledger Formula & Atomic Transaction Persistence
- Story 5.3: Payment Idempotency, Concurrency Control & Correction-Pending Lock
- Story 5.4: Immutable Receipt Snapshot Model, Watermarked Reprints & Audit Logging
- Story 5.5: Controlled Financial Correction & Shop Owner Reversal Approval Workflow
- Story 5.6: Staff-Proposed, Pending-Approval Balance Adjustments (Partial Forgiveness)

## Requirements & Constraints

- Payment > 0; payment exceeding valid outstanding balance is blocked; payment < balance → Partial Payment; payment == balance → Full Settlement, zero, Settled.
- Valid Outstanding Balance = Principal − Σ Payments + Σ Approved Reversals ± Σ Approved Adjustments. 64-bit integer minor units; 100 = 1 LKR; no double/float; max two decimals input.
- Ledger posting + balance update + lock change run in one atomic transaction; any failure rolls back completely.
- Idempotency: UUIDv4 key; duplicate request returns original; concurrency re-checks against updated balance; stable key reused across retry.
- Correction-pending lock: while correction or adjustment is `pending_approval`, payments + new adjustments are blocked strictly on that credit; other credits operational; approval/rejection lifts.
- Payment corrections / reversals: mandatory reason; originals preserved; immutable compensating entries; **Shop Owner approval**; `applyImmediately` not used for payment corrections.
- **Propose adjustment:** any active user may propose debit/credit or desired new effective balance; delta derived; positive integer minor units; mandatory reason; `pending_approval`; no balance change until approval; **any active user may approve/reject adjustment in v1**; `approveCorrections` retained but non-enforcing for adjustment; no owner-only for adjustment; no schema change; payment-reversal owner approval unchanged; owner-direct adjustment separate; adjustment approval locked offline.
- Approval re-reads + re-validates inside transaction; posts immutable `adjustment_debit` / `adjustment_credit`; atomic lock lift; full forgiveness → settled + settled_at; rejection balance unchanged + mandatory reason + lock lift; no double-approve.
- Audit: payment, correction/adjustment request/approve/reject, reprints; actor IDs; approver; target credit; direction; amount; pre/post balance; timestamps; justification; arithmetic discrepancy high-severity.
- Confirmed payment → immutable receipt snapshot; reprint `*** REPRINT ***`; no new financial transaction; historical snapshots immutable.

## Technical Decisions

- Feature slice payments/customers existing; domain pure Dart; data Drift/PostgreSQL; presentation Flutter.
- `Money` immutable int minorUnits LKR; SQLite INTEGER; PostgreSQL BIGINT; presentation formatting.
- Dual-tier persistence; PostgreSQL authoritative + RLS tenant; append-only financial records; adjustments discrete compensating entries; cached balance updated only inside same transaction; unique `(tenant_id, idempotency_key)` + `(tenant_id, client_operation_id)`; PendingServerAck vs ConfirmedByServer.
- `credit_corrections` + `direction`; `pending_approval`; `credit_ledger_entries` supports `adjustment_debit`/`adjustment_credit`; no new permission; no schema change for this correction; originalPaymentId null for adjustments; payment corrections separate.
- `CreditFinancialState`; Riverpod; `isPaymentLocked`; adjustment approval high-risk locked offline; active session + tenant checks server-side.
- RBAC 14 permissions; `recordPayments` + `requestCorrections` non-enforcing; `approveCorrections` retained + non-enforcing for adjustment in v1; payment correction approval `approveCorrections`; Shop Owner payment reversal; no UI-only security.
- Tests: domain, Drift rollback/concurrency, real PostgreSQL RLS/audit, adjustment any-user approval, payment-correction owner-only, deactivated, no double, offline, lock, in-txn, idempotency, full forgiveness; `flutter analyze` + `flutter test`.

## UX & Interaction Patterns

- Payment amount Money; `0 < amount ≤ balance`; live preview; idempotent disable.
- Credit details balance hero; locked banner; reverse-chron history; payment blocked while pending.
- **Propose adjustment** single-column; current balance + status + eligibility; `Adjustment type` **Reduce balance** (`adjustment_credit`) / **Increase balance** (`adjustment_debit`); **Amount + direction** default; optional **New effective balance**; current → adjustment → balance after approval; no optimistic balance; `Reason (required for audit)`; **Submit for approval** → **Pending approval**; payments locked; any active user approve/reject adjustment; `Pending approval`; rejected mandatory reason; `Settle in full` payment unchanged; canonical `LKR`; `Money.format`.
- Native form semantics; inline validation + blocked reason; `aria-invalid` + `aria-describedby`; `aria-live`; `aria-busy`; `aria-disabled`; focus; keyboard; >=44px; safe-area sticky; no truncation; reduce-motion; no color-only.
- Approved change proposal: `_bmad-output/planning-artifacts/sprint-change-proposal-2026-11-27.md`.

## Cross-Story Dependencies

- Upstream Story 1.1 Money; Story 1.6 shop profile/timezone; Story 1.7 roles; Story 4.3 disbursed credits; active session + tenant.
- Within Epic 5: 5.1→5.2→5.3→5.4; 5.5 payment corrections; 5.6 pending any-user adjustments; 5.3 lock; 5.5 owner payment reversal preserved.
- Downstream Epic 6 overdue; Epic 7 dashboards/exports/audit.
- Offline sync idempotent; adjustment proposing/approval requires server; no offline apply.
