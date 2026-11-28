---
title: 'Story 5.6: Staff-Proposed, Pending-Approval Balance Adjustments (Partial Forgiveness)'
type: 'feature'
created: '2026-11-27'
status: 'done'
route: 'dispatch'
review_loop_iteration: 0
baseline_commit: 'eca788e333bb6afe34323f97b3e3763d0218cd3d'
story_key: '5-6-staff-proposed-owner-approved-balance-adjustments-partial-forgiveness'
context:
  - 'C:\projects\credit_system\_bmad-output\implementation-artifacts\epic-5-context.md'
  - 'C:\projects\credit_system\_bmad-output\planning-artifacts\sprint-change-proposal-2026-11-27.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Propose adjustment currently applies immediately on `AdjustmentProposalScreen`, while adjustment approval is owner-only; sources conflict on pending vs immediate and owner vs any-user approval. **Approach:** redesigned staff-originated balance adjustments use `pending_approval`, no balance change until approval, and any active user may approve/reject adjustments in v1; payment reversals remain Shop Owner-approved; no schema change.

## Boundaries & Constraints

**Always:**
- Any active user may propose; proposal `originalPaymentId == null`; direction `debit`/`credit`; positive integer minor units; mandatory non-empty trimmed reason; amount+direction or desired new effective balance derives positive delta + direction.
- `AdjustmentProposalScreen` uses `applyImmediately: false`; label **Propose adjustment**; **Submit for approval**; pending **Pending approval**; no optimistic balance; no balance change until approval.
- `pending_approval`; correction-pending lock on that credit only; blocks payments + new adjustments; lifts on approve/reject; no offline apply/approval; stable idempotency key reused across retry; active + tenant checked.
- Any active user may approve/reject **adjustments**; `approveCorrections` retained but non-enforcing for adjustment; rejection mandatory reason; payment corrections remain Shop Owner-approved; `applyImmediately` rejected for `originalPaymentId != null`.
- Eligibility active/overdue + positive balance + no pending correction; server re-reads + re-validates inside transaction at submit + approval; no negative resulting balance; no no-op; reduce amount <= balance; concurrent change rolls back; atomic.
- Immutable `adjustment_debit`/`adjustment_credit`; append-only audit Category 7 proposal/approve/reject; actor IDs; approver; target credit; direction; amount; pre/post; reason; timestamp; lock; full forgiveness `settled` + `settled_at` + workflow `disbursed`; no double-approve; no double-post.

**Never:** no schema/migration; no new permission; no owner-only adjustment; no `applyImmediately` for redesigned staff-originated adjustment; no payment-correction behavior change; no raw balance edit; no silent error/success; no floating-point money; no `Settle the balance` for adjustment; don't rename **Settle in full** payment.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| HAPPY_PROPOSE | Active/overdue disbursed credit; positive balance; no pending; active user; valid amount/direction; mandatory reason | `pending_approval`; lock; no balance change; Pending approval | retain inputs; no silent success |
| DERIVE_DELTA | Desired new effective balance | Derived positive delta + direction; same validation; `0.00` allowed only reduce-to-zero; no-op rejected | invalid/over-balance/negative rejected |
| APPROVE_ADJUSTMENT | Pending adjustment; active user | Re-validate; immutable `adjustment_debit`/`adjustment_credit`; atomic balance; lift lock; Category 7 | stale/negative/concurrent rollback |
| REJECT_ADJUSTMENT | Pending adjustment; active user; mandatory reason | `rejected`; balance unchanged; lock lifts; audit | blank reason rejected |
| PAYMENT_CORRECTION | `originalPaymentId != null`; pending correction | Existing owner-only payment reversal; `applyImmediately` rejected | `PermissionDeniedException` |
| PAY_WHILE_PENDING | Payment on locked credit | Blocked; other credits work | correction-pending error |
| INELIGIBLE | Not active/overdue; zero/negative balance; pending; inactive; cross-tenant | Reject | validation/permission error |
| INVALID_MONEY | Zero/negative; >2dp; malformed; over-balance; no-op | Reject | exact rule + current value |
| DUPLICATE | Same key retry; double approve; double reject | Original result; no duplicate; no double lock/post | idempotency; concurrent `StateError` |
| OFFLINE | Offline propose/approve/reject | Not applied; no lock lift offline | blocked; retry server |
| FULL_FORGIVENESS | Credit adjustment to zero | Settled; no negative; immutable adjustment | atomic |
</frozen-after-approval>

## Code Map

- `lib/features/customers/data/daos/correction_dao.dart` -- `requestCorrection`, `applyImmediately`, `approveCorrection`, `rejectCorrection`, `_checkAdjustmentEligibility`, idempotency, lock, ledger, audit; split adjustment auth from payment-correction auth; don't change schema.
- `lib/features/customers/presentation/adjustment_proposal_screen.dart` -- currently `applyImmediately:true`, `Submit adjustment`; change to pending any-user flow + canonical labels + stable retry key; keep validation.
- `lib/features/customers/presentation/correction_review_screen.dart` -- currently owner-only; allow any active user for adjustments; owner-only payment corrections; stable retry keys.
- `lib/features/customers/presentation/customer_profile_screen.dart` + `credit_adjustment_action.dart` -- canonical **Propose adjustment**; don't rename **Settle in full**; no schema.
- `test/unit/features/customers/correction_adjustment_dao_test.dart` -- applyImmediately tests; add pending any-user approval/rejection; no self-approval for payment only; no double; in-txn; offline not testable here.
- `test/unit/features/customers/correction_dao_test.dart` -- payment correction owner-only; no self; active; regression.
- `test/widget/features/customers/adjustment_proposal_screen_test.dart` -- `applyImmediately` behavior/labels; pending; stable key; invalid.
- `test/widget/features/customers/correction_review_screen_test.dart` -- any-user adjustment; owner payment; reject; negative; accessible.
- `_bmad-output/...` -- already approved proposal; don't edit frozen history.

## Tasks & Acceptance

**Execution:**
- [x] `correction_dao.dart` -- `applyImmediately:false` path remains; authorization split `originalPaymentId == null`; preserve `applyImmediately` immediate only non-payment separate; no self-approval restriction for adjustment; payment correction owner + no self; in-txn re-validate; stable idempotency; audit; no schema.
- [x] `adjustment_proposal_screen.dart` -- `applyImmediately:false`; **Submit for approval**; pending; no immediate `pop(true)` balance assumption; stable `_submissionKey` reused on retry/reset on edit; canonical labels; no raw success.
- [x] `correction_review_screen.dart` -- any active adjustment approval/rejection; owner-only payment correction; `_canReviewCorrection`; filtered pending; stable keys; UI.
- [x] `customer_profile_screen.dart` / `credit_adjustment_action.dart` -- **Propose adjustment**.
- [x] tests -- cover I/O + AC; run analyzer + tests.

**Acceptance Criteria:**
- Given active disbursed active/overdue positive-balance credit no pending + active user + valid reason, when propose, then `pending_approval`, lock, no balance change.
- Given pending adjustment + active user, when approve/reject, then adjustment any-user allowed; payment correction owner-only; in-txn re-validate; no double; lock lifts.
- Given redesigned `AdjustmentProposalScreen`, when submit, then `applyImmediately:false`, **Submit for approval**, not immediate.
- Given `originalPaymentId != null`, when `applyImmediately:true`, then reject; payment-correction auth unchanged.
- Given invalid money/no-op/over-balance/negative/pending/ineligible/inactive/cross-tenant/blank reason, then reject; no partial commit.
- Given zero result full forgiveness approved, then settled + immutable adjustment + lock lifted atomically.
- Given `flutter analyze` + `flutter test`, then clean/green.

## Implementation Notes

## Spec Change Log

## Review Triage Log

| # | Source | Title | Verdict | Location |
|---|--------|-------|---------|----------|
| 1 | blind-hunter+acceptance-auditor | Audit category hardcoded to 7 in approveCorrection/rejectCorrection instead of splitting adjustment(7)/payment-correction(6) like requestCorrection | [x] medium | lib/features/customers/data/daos/correction_dao.dart:784,952 |
| 2 | verification-gap | rejectCorrection by non-owner for balance adjustments not tested | [x] medium | test/unit/features/customers/correction_adjustment_dao_test.dart |
| 3 | acceptance-auditor | No test exercising full-forgiveness approve → settled + settled_at + lock lifted atomically (AC 6 / I/O FULL_FORGIVENESS) | [x] medium | test/unit/features/customers/correction_adjustment_dao_test.dart |
| 4 | blind-hunter | Sticky action bar per DESIGN.md not implemented; submit button is plain scrolling Column button | [x] medium | lib/features/customers/presentation/adjustment_proposal_screen.dart |
| 5 | blind-hunter | DESIGN.md token components (adjustment-summary, balance-preview, validation-message, blocked-message) not implemented; screen uses plain Card/Text/TextStyle(color: Colors.red) | [x] medium | lib/features/customers/presentation/adjustment_proposal_screen.dart |
| 6 | blind-hunter | payment_dao.dart throws CreditOverpaymentException for correction-pending lock instead of dedicated lock exception | [x] medium | lib/features/customers/data/daos/payment_dao.dart:182-183,231-232 |
| 7 | blind-hunter | Orange hardcode (Colors.orange) vs design token (warning) for pending banner | [x] low | lib/features/customers/presentation/adjustment_proposal_screen.dart (~1307) |
| 8 | blind-hunter | Stale owner-approval spec contradicts new any-user-approval workflow | defer (pre-existing; fix edits a spec file) | _bmad-output/implementation-artifacts/spec-5-6-staff-proposed-owner-approved-balance-adjustments-partial-forgiveness.md |

Rejected (false):
- sprint-change-proposal artifact missing — file exists and approved (untracked, absent from `git diff HEAD` only).
- rejectCorrection blank rejectionReason not validated — validation present at correction_dao.dart:908-915.
- aria attributes omitted — Flutter uses Semantics model, not aria; premise does not apply.
- sprint-status timestamp inconsistency — generated = creation date, last_updated = modification date; different semantics.

## Design Notes

Canonical labels: **Propose adjustment**, **Submit for approval**, **Pending approval**, `pending_approval`, `Correction-pending lock`, **Adjustment type**, **Reduce balance** (`adjustment_credit`), **Increase balance** (`adjustment_debit`), **Amount + direction**, **New effective balance**, `Current balance`, `Balance after approval`, **Reason (required for audit)**, **Settle in full** payment. Approved source: `sprint-change-proposal-2026-11-27.md`.

## Verification

**Commands:**
- `flutter analyze` -- no issues.
- `flutter test` -- all green.
- `flutter test test/unit/features/customers` + `flutter test test/widget/features/customers` -- focused.
