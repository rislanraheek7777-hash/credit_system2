---
title: 'Customer soft delete with settled credits'
type: 'feature'
created: '2026-11-26'
status: 'done'
route: 'oneshot'
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** The customer profile currently allows soft delete only when a customer has zero credit rows, so a customer whose credits are all settled remains undeletable. Staff need to remove erroneous or test customers whose financial obligations are fully closed.

**Approach:** Allow the owner-gated soft delete when the customer has no credit rows or every credit row has status `settled`. Any credit row whose status is not `settled` (active, overdue, cancelled, or pending-disbursement) still blocks deletion. The UI eligibility check and the DAO re-check must use the same rule. All existing soft-delete mechanics stay unchanged: active Shop Owner gate, `customers.deleted_at`, hidden from lists/search/pickers, category-1 `customer_soft_deleted` audit entry queued `pending_server_ack`, and no side effects on credits, collateral, photos, or audit records.

</frozen-after-approval>

## Implementation Notes

- Applied the approved 2026-11-26 change proposal `sprint-change-proposal-2026-11-26-customer-delete-settled-credits.md`.
- Eligibility is now `no credit row whose status is not settled` in both places: the profile's build-time `deleteBlockedByCredits` and the DAO transaction re-check.
- Surprise found during implementation: `_deleteCustomer` had a **second** tap-time guard using `_credits.isNotEmpty`. It was updated to the same settled-only predicate with the same message, otherwise the enabled button would still have been blocked on tap.
- DAO re-check loads the customer's credit rows and compares `credit.status` to `CreditStatus.settled.value` in Dart (no new Drift helper); `CreditStatus` was newly imported into `customer_dao.dart`.
- Amended the frozen 2026-11-19 soft-delete spec in place (Intent, Boundaries, matrix, Decisions, AC, Code Map, Spec Change Log) so it no longer claims any credit row blocks deletion.
- Added the 2026-11-26 decision as an open action item under epic 2 in `sprint-status.yaml`; that new entry was kept on a single YAML line to avoid adding to pre-existing wrapping debt.
- Verification: `flutter analyze` → `No issues found!`; `flutter test test/unit/features/customers/customer_dao_test.dart test/widget/features/customers/customer_profile_screen_test.dart` → 54/54 passed. The pre-existing `payment_screen_test.dart` failure at line 167 was not re-run and is unrelated.

## Review Triage Log

| # | Verdict | Finding / evidence | Route |
|---|---------|--------------------|-------|
| 1 | medium (real, pre-existing) | Frozen 5.6 spec body still describes request→lock→owner-approve while its change log describes immediate posting. Unrelated to customer delete; needs its own CC amendment. | defer |
| 2 | medium (real, pre-existing) | `credit_adjustment_action.dart` docs/lock notice still describe owner approval; not touched by this change. | defer |
| 3 | medium (real, pre-existing) | Adjustment screen still uses proposal wording while posting immediately; part of the ungating bundle. | defer |
| 4 | medium (real) | Two actions labelled "Settle" with different semantics; caused by the earlier explicit label-only request, which accepted this trade-off. | defer |
| 5 | medium (real, pre-existing) | `payment_screen.dart` adjustment row nested in `if (canPay)`; ungating left that entry point gated by payment eligibility. | defer |
| 6 | high (real, pre-existing) | `correction_dao.dart` marks fully forgiven pending-disbursement credits as `disbursed`; no test covers it. | defer |
| 7 | high (real, pre-existing) | Immediate adjustment writes both `request_correction` and `approve_correction` audit rows; new discriminator not in the 14-event catalog. | defer |
| 8 | high (real, pre-existing) | Immediate-approval sync row uses fresh UUIDv4 instead of the guard's `client_operation_id`, breaking replay identity for the financial write. | defer |
| 9 | high (real, pre-existing) | Immediate path self-reviews (`reviewedByUserId = actor.id`) while normal approval forbids it; no policy/test. | defer |
| 10 | false | New spec being `in-progress` without verification was workflow state mid-run; finalization now sets `status: done` and records verification. | resolved |
| 11 | maybe-false (medium/high if true) | Settled-credit customers with collateral in custody vanish from search/pickers; no reachable navigation to collateral return was found in `lib/`, so reachability is unproven. | defer |
| 12 | low (real, pre-existing) | `sprint-status.yaml` has a trailing-space story key, wrapped action strings, absolute Windows refs, and mismatched retro status/IDs. The new action item added by this change was normalized. | defer |
| 13 | medium (real, pre-existing) | `applyImmediately` tests omit deactivated-actor rejection, full forgiveness of pending-disbursement, and audit/sync row count. | defer |
| 14 | low (real, pre-existing) | Reason field error banner can persist after correction because `onChanged`/error clearing was removed. | defer |
| 15 | low (real, pre-existing) | `_ineligibilityReason` doc comment still mentions confirming cash disbursement first. | defer |
