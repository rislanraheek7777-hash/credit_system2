---
title: Sprint Change Proposal — Propose Adjustment Pending Any-User Approval
date: 2026-11-27
status: approved
trigger: Propose adjustment semantics conflict across UX, PRD, architecture, AGENTS.md, Story 5.6 spec, shipped code, and permission docs
issue_type: misunderstanding original requirements + inconsistent implementation
mode: incremental
selected_approach: Direct Adjustment + policy reconciliation
---

# Sprint Change Proposal — Propose Adjustment Pending Any-User Approval

## 1. Issue Summary

**Problem.** The redesigned **Propose adjustment** UX and user decision require **pending any-user approval**, but sources and shipped code disagree:

- UX redesign says `pending_approval`, `Submit for approval`, `Pending approval`, no balance change until approval, any active user may approve/reject.
- PRD **FR-22** says staff-proposed, **Shop Owner-approved**, `pending_approval`, no self-approval, plus separate **owner-direct** adjustment.
- Architecture **AD-1/AD-3/AD-6** says Shop Owner approval, `approveCorrections`, adjustment approval locked offline.
- `AGENTS.md` says `approveCorrections` non-enforcing + any active user may approve/reject pending corrections, conflicting with shipped `approveCorrection`.
- `spec-5-6` says owner-only approval + no self-approval, but implementation notes record 2026-11-26 immediate-apply for `AdjustmentProposalScreen`.
- Shipped `AdjustmentProposalScreen` uses `applyImmediately: true`.
- Shipped `CorrectionDao.approveCorrection` is **Shop Owner only** + no self-approval.
- Permission counts drift: **12 enforcing + 2 non-enforcing** vs **13 + 3**.
- Labels drift: `Propose adjustment`, `Request Balance Adjustment`, `Settle in full`, `Settle the balance`, `Submit for approval`, `Submit adjustment`, `Pending approval`, `pending_approval`, `Correction Pending Approval`, `Correction-pending lock`, `adjustment_credit` / `adjustment_debit`, `credit` / `debit`, `Reduce balance` / `Increase balance`.

**Discovery context.** Found during `bmad-ux` validation and `bmad-correct-course`, triggered by **Story 5.6** and better UI design for **Propose adjustment**.

**Canonical decision.** **Pending any-user approval** for **staff-proposed balance adjustments**:
- Any active user may propose.
- Proposal records `pending_approval`.
- Correction-pending lock on that credit blocks payments + new adjustments on that credit only.
- No balance change until approval.
- Any active user may approve/reject adjustment in v1.
- `approveCorrections` remains in 14-permission catalog but is **non-enforcing for adjustment approval** in v1.
- Rejection requires mandatory reason; balance unchanged; lock lifts.
- Approval posts immutable `adjustment_debit` / `adjustment_credit`; atomic; re-validate; lock lifts; full forgiveness → settled.
- **Payment reversals / payment corrections (Story 5.5) remain Shop Owner-approved**; `applyImmediately` is not used for payment corrections.
- **Owner-direct adjustment** remains separate if retained; Shop Owner only.
- **Offline:** proposing/approving adjustments requires server; no silent offline apply; no offline approval.
- **No schema change.**

## 2. Impact Analysis

### Epic impact
- **Epic 5** remains `in-progress`; **Story 5.6** remains in Epic 5; no new epic; no resequencing; MVP not reduced.
- **Story 5.6** acceptance criteria change: owner-approved → pending any-user approval for adjustments; `Request Balance Adjustment` → **Propose adjustment**; owner-only → any active user for adjustment approval; `applyImmediately` not used for redesigned screen; immediate-apply note superseded.
- **Story 5.3** correction-pending lock wording changes: `pending approval`, not specifically `pending Shop Owner approval`; credit-scoped; lifted on approve/reject.
- **Story 5.5** payment correction workflow remains; owner approval; `applyImmediately` rejected for `originalPaymentId != null`; no accidental leakage.
- Other epics unaffected; payment lock consumers need canonical lock wording.

### Artifact conflicts
- **PRD FR-22:** amend manual balance adjustment governance; FR-23 lock wording; preserve payment-reversal owner approval; `approveCorrections` handling; `Request Corrections` vs `Request Balance Adjustment`.
- **Architecture:** AD-1/AD-3/AD-6 update adjustment approval + `approveCorrections` + offline + append-only/cached balance wording; no data model change.
- **UX:** align `EXPERIENCE.md`, `DESIGN.md`, mock; canonical labels; accessibility; remove `[NOTE FOR UX]`.
- **`epics.md`:** Story 5.6 + Story 5.3 + Story 5.5 + Epic 5.
- **`spec-5-6`:** reconcile contradictory frozen intent + implementation notes + review triage.
- **`AGENTS.md`:** reconcile `approveCorrections`, counts, labels, adjustment vs payment-correction approval.
- **`ARCHITECTURE-SPINE.md`:** update wording.
- **`sprint-status.yaml`:** update open action items; don't mark done until applied.
- **`deferred-work.md`:** mark relevant items only after implementation; don't delete ledger.
- **Prior change proposals:** supersede only conflicting Propose adjustment semantics; leave historical records unchanged.

### Technical impact
- `AdjustmentProposalScreen`: stop `applyImmediately: true` for redesigned flow; submit `applyImmediately:false`; pending; canonical labels; native form; stable idempotency; validation.
- `CorrectionDao.requestCorrection`: keep pending; active + tenant + eligibility; in-transaction re-validation; lock; stable `client_operation_id`.
- `CorrectionDao.approveCorrection`: adjustment approval any active user; payment correction owner-only; in-transaction re-validation; idempotent; immutable ledger; lock lift; full forgiveness settled.
- `CorrectionDao.rejectCorrection`: match policy; mandatory reason; lock lift.
- `CorrectionReviewScreen`: any-user adjustment approval vs owner-only payment correction; accessible; no negative post-balance; rejection reason.
- `CustomerProfileScreen`: **Propose adjustment**.
- Tests + `flutter analyze` + full `flutter test`; real PostgreSQL/RLS integration if available; no schema change.

## 3. Recommended Approach

**Selected: Option 1 — Direct Adjustment + policy reconciliation.** Modify Story 5.6 + related stories + artifacts; no rollback; no MVP scope reduction; no new permission; no schema change.

**Why.** Minimal change; reuses existing `credit_corrections` + `direction`, `pending_approval`, correction-pending lock, idempotency, atomic transaction, immutable ledger; aligns user choice + `AGENTS.md`; preserves payment-reversal safety; avoids immediate-apply conflict.

**Alternatives considered.**
- **Pending owner approval:** matches PRD + current `approveCorrection`; safer separation of duties; rejected because user explicitly chose pending any-user approval.
- **Immediate apply:** matches current `AdjustmentProposalScreen` + 2026-11-26 note; simpler; rejected because user chose pending any-user approval and PRD safeguards.
- **Rollback:** not viable; no need.
- **MVP reduction:** not needed.

**Effort.** **Medium.** **Risk.** **Medium** due permission + semantic reconciliation; mitigated by tests + no schema change. **Timeline.** No resequencing; add hardening within Story 5.6.

## 4. Detailed Change Proposals

### Proposal 1 — PRD FR-22 / FR-23 [APPROVED]
**OLD:** staff-proposed, owner-approved; `approveCorrections`; no self-approval; pending Shop Owner approval.  
**NEW:** staff-proposed pending any-user approval; `pending_approval`; any active user approve/reject adjustment; `approveCorrections` non-enforcing for adjustment; no owner-only; **payment reversals remain owner-approved**; owner-direct separate; lock pending approval.  
**Rationale:** canonical user choice + `AGENTS.md` + UX + money safety.

### Proposal 2 — Architecture AD-1/AD-3/AD-6 [APPROVED]
**OLD:** Shop Owner-approved adjustments; `approveCorrections` owner-only; pending Shop Owner.  
**NEW:** approved request + any active user for adjustment; owner-only payment corrections; `approveCorrections` non-enforcing for adjustment; offline locked; append-only ledger; no schema. Clarify cached balance in-transaction vs no in-place manual edits.  
**Rationale:** consistency + authorization.

### Proposal 3 — UX [APPROVED]
**OLD:** `[NOTE FOR UX]`, conflicts, drift.  
**NEW:** canonical **Propose adjustment**, `Submit for approval`, `Pending approval`, `Adjustment type`, `Reduce balance`, `Increase balance`, `adjustment_credit`, `adjustment_debit`, `Current balance`, `Balance after approval`, `Reason (required for audit)`, **Settle in full** payment preserved; accessibility.  
**Rationale:** better UI + canonical contract.

### Proposal 4 — Epics + Story 5.6 [APPROVED]
**OLD:** Story 5.6 `Staff-Proposed, Owner-Approved`, `Request Balance Adjustment`, owner-only approve, `STAFF_APPROVE blocked`, `OWNER_APPROVE`.  
**NEW:** `Staff-Proposed, Pending-Approval`, **Propose adjustment**, any active user approve/reject adjustment, payment correction owner-only; Story 5.3/5.5 aligned.  
**Rationale:** implementation source + tests.

### Proposal 5 — spec-5-6 + AGENTS + sprint-status [APPROVED]
**OLD:** contradictory owner-only + immediate-apply + `applyImmediately` + `approval remains owner-only` + `approveCorrections owner-only` + `Request Balance Adjustment`.  
**NEW:** supersede contradictions; keep history; canonical policy; reconcile counts; no schema.  
**Rationale:** prevent future drift.

### Proposal 6 — Code + tests [APPROVED]
**OLD:** `applyImmediately: true`, `Submit adjustment`, `Request Balance Adjustment`, owner-only `approveCorrection`, tests owner-only.  
**NEW:** `applyImmediately:false`, `Submit for approval`, **Propose adjustment**, adjustment any-user approve/reject, payment correction owner-only; stable idempotency; tests.  
**Rationale:** implement canonical semantics.

## 5. MVP Impact & Action Plan

**MVP affected?** No scope reduction; requirement clarification + permission policy alignment.  
**Dependencies:** Story 5.3, 5.5, existing `credit_corrections.direction`, `pending_approval`, `CorrectionReviewScreen`, `CorrectionDao`, `Money`, idempotency.  
**Sequencing:** approve proposal → apply artifact edits → implement code → tests → `flutter analyze` + `flutter test` → code review → reconcile sprint-status.

## 6. Implementation Handoff

**Scope classification: Moderate.** Requires backlog/doc reorganization + developer implementation + PO policy confirmation.

**Handoff.**
- **Product Owner:** approve canonical semantics; reconcile previous 2026-11-17/2026-11-26 decisions; decide no-self-approval separately if desired; confirm `approveCorrections` non-enforcing.
- **Architect:** update architecture + permission counts + offline + append-only/cached balance wording; confirm no schema.
- **Developer:** apply PRD/epics/spec/UX edits; implement `CorrectionDao`, screens, labels, idempotency, tests; run analyze + tests.
- **Test Architect:** add adjustment any-user approval; payment-correction owner-only; deactivated; no double; offline; lock; in-txn; idempotency; full forgiveness.
- **Project Context:** update `AGENTS.md`; later run `bmad-project-context` if needed.

**Success criteria.**
- One canonical Propose adjustment semantic across docs + code + tests.
- Story 5.6 ACs updated + tests green.
- `approveCorrections` + counts reconciled.
- `applyImmediately` not used for redesigned staff-originated adjustment.
- Payment reversal owner approval preserved.
- `flutter analyze` clean; `flutter test` green.
- No schema change.
- `sprint-status.yaml` updated only after approval/implementation.

## Checklist status
- [x] 1.1 triggering story
- [x] 1.2 core problem
- [x] 1.3 evidence
- [x] 2.1 current epic
- [x] 2.2 epic-level changes
- [x] 2.3 remaining epics
- [x] 2.4 invalidated/new epics
- [x] 2.5 order/priority
- [x] 3.1 PRD conflicts
- [x] 3.2 architecture conflicts
- [x] 3.3 UX conflicts
- [x] 3.4 other artifacts
- [x] 4.1 direct adjustment
- [x] 4.2 rollback
- [x] 4.3 MVP review
- [x] 4.4 recommended path
- [x] 5.1 issue summary
- [x] 5.2 epic/artifact impact
- [x] 5.3 recommended path
- [x] 5.4 MVP + action plan
- [x] 5.5 handoff
- [x] 6.1 checklist complete
- [x] 6.2 accuracy reviewed
- [x] 6.3 explicit user approval
- [x] 6.4 sprint-status update
- [x] 6.5 handoff plan

**Next:** approve / revise.
