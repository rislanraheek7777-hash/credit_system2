---
title: 'Sprint Change Proposal — Ungated Settle / Payment / Correction-Request / Adjustment-Proposal Actions'
type: 'sprint-change-proposal'
created: '2026-11-26'
status: 'applied'
mode: 'batch'
applied_on: '2026-11-26'
trigger_decision_date: '2026-11-26'
requested_by: 'Raheek'
affected_artifacts:
  - prd
  - epics
  - architecture
  - ux-experience
  - agents-context
  - sprint-status
  - spec-5-6
  - spec-credit-settle-button
---

# Sprint Change Proposal — Ungated Settle / Payment / Correction-Request / Adjustment-Proposal Actions

## Checklist Status

| Section | Item | Status |
|---|---|---|
| 1.1 | Triggering story / change identified | Done — Story 5.6 review + settle-flow change bundle, 2026-11-26 |
| 1.2 | Core problem defined | Done — human decision overrides the frozen `recordPayments`/`requestCorrections` gates |
| 1.3 | Evidence gathered | Done — code diff, green tests, `flutter analyze` clean |
| 2.1–2.5 | Epic impact | Done — Epic 5 in-progress; Epics 1, 5, 7 text affected; no epic re-plan |
| 3.1 | PRD conflicts | Action-needed — FR-6, FR-21, FR-22, FR-33, Glossary |
| 3.2 | Architecture conflicts | Action-needed — AD-6 rules 1, 2, 9 |
| 3.3 | UX conflicts | Action-needed — EXPERIENCE.md IA row, Credit Details, Permission-Aware UI |
| 3.4 | Other artifacts | Action-needed — AGENTS.md, sprint-status.yaml, spec 5.6, settle-button spec |
| 4.1–4.4 | Path forward | Done — Direct Adjustment (Option 1) |
| 5.1–5.5 | Proposal components | Done — this document |
| 6.1–6.3 | Final review + approval | Pending human approval |
| 6.4 | sprint-status update | Deferred to approval (proposal CC-19) |
| 6.5 | Handoff confirmed | Pending human approval |

---

## 1. Issue Summary

**Problem.** On 2026-11-26 the human decided that every settle-flow action must be available to **every active user, regardless of role or permission**. Implementation followed immediately and is present in the working tree: the `recordPayments` and `requestCorrections` gates were removed from the presentation layer *and* from the data layer.

**Context of discovery.** The decision surfaced during review of the settle-flow change bundle (Story 5.6 partial-forgiveness proposal + the 2026-11-18 settle summary screen). The reviewer flagged that the UI and both DAOs were being ungated without a corresponding artifact amendment; the human confirmed the allow-all behaviour is the new intent.

**Evidence (working tree, uncommitted).**

| Surface | Before | After |
|---|---|---|
| `credit_adjustment_action.dart:55` | `actor.hasPermission(AppPermission.requestCorrections)` | `actor.isActive` |
| `credit_settle_action.dart:47` | `actor.hasPermission(AppPermission.recordPayments)` | `actor.isActive` |
| `adjustment_proposal_screen.dart` | `_canRequestAdjustment` permission check + submit block | removed; submit gated only by eligibility + input validity |
| `correction_request_screen.dart` | `_canRequestCorrection` gate + inline notice | removed |
| `payment_screen.dart` | `_canRecordPayment` / `_canRequestCorrection` gates | removed; only `_canReviewCorrections` remains |
| `settle_summary_screen.dart` | same gates; adjustment row hidden without `requestCorrections` | removed; only `_canApproveCorrections` remains |
| `customer_profile_screen.dart` | credit-tile tap showed "You do not have permission to record payments." | tap routes every active actor |
| `payment_dao.dart:107` | `AuthorizationGuard.checkPermission(recordPayments)` | active-account check only |
| `correction_dao.dart:171` | `AuthorizationGuard.checkPermission(requestCorrections)` | active-account check only |
| Labels | two identical "Settle" buttons | "Settle in full" (payment) vs "Propose adjustment" (forgiveness) |

**Verification already run.**
- `flutter analyze` → `No issues found!`
- `flutter test test/widget/features/customers/adjustment_proposal_screen_test.dart` → `+8: All tests passed!` (includes "a cashier without requestCorrections can submit a proposal").

**What is *not* changed.** Approval and governance actions remain gated: `approveCorrections` / owner role for approving or executing adjustments and corrections, Shop Owner for due-date extension and administrative closure, `confirmCreditDisbursement`, `confirmCollateralReturn`, `viewFinancialReports`, `viewAuditLogs`, and all PII masking. Deactivated accounts are still rejected (`PermissionDeniedException`). Tenant isolation is untouched.

**Accepted risk (recorded, not silently absorbed).** There is no compensating server-side permission check for these two actions in v1. PostgreSQL RLS scopes by tenant only. This is an explicit human decision, not an implementation drift.

---

## 2. Impact Analysis

### 2.1 Epic Impact

- **Epic 5 (in-progress)** — contains the affected stories (5.1 payments, 5.5 corrections, 5.6 adjustments). The epic remains completable as planned; only permission wording changes. No scope reduction.
- **Epic 1 (done)** — Story 1.7/1.8 own the RBAC catalog and session revocation. Catalog membership is unchanged; only enforcement semantics for two toggles change. No rework.
- **Epic 7 (done)** — Story 7.4 owns the RBAC boundary test gate; its "all 14 toggles" claim becomes inaccurate. Text amendment only.
- **Epics 2, 3, 4, 6, 8** — unaffected. Their permissions (`registerCustomers`, `createCredits`, `confirmCreditDisbursement`, `confirmCollateralReturn`, `viewOverdueCredits`, `recordCustomerNotes`, owner-only extension) remain enforcing.

No epic added, removed, re-sequenced, or re-prioritized.

### 2.2 Story Impact

| Story | Impact |
|---|---|
| 5.1 Payment submission | AC precondition `recordPayments` no longer applies |
| 5.5 Correction workflow | AC precondition `requestCorrections` no longer applies; approval gate unchanged |
| 5.6 Balance adjustments | AC precondition `requestCorrections` no longer applies; owner approval gate unchanged |
| 7.4 RBAC boundary gates | Test matrix shrinks from 14 to 12 enforcing toggles |
| 1.8 Offline/session | "financial reversals/corrections require online authorization" needs to say *approvals* |

No story is added or removed.

### 2.3 Artifact Conflicts

| Artifact | Conflict |
|---|---|
| PRD FR-6 | "Attempting any action without the corresponding permission toggle enabled is blocked on the server side" |
| PRD FR-21 | "Counter Staff with payment recording permissions"; "Requires `Record Payments` permission" |
| PRD FR-22 | "Counter Staff holding `requestCorrections` may propose"; permissions bullet |
| PRD FR-33 | "verifies all 14 permission toggles" |
| PRD Glossary | "Counter Staff … based on assigned permissions" |
| Epics FR-6 summary, AD-6 summary | "14-permission catalog enforced on client and server" |
| Epics 5.1 / 5.5 / 5.6 ACs | `recordPayments` / `requestCorrections` preconditions |
| Epics 7.4 | "all 14 RBAC permission toggles" |
| Epics 1.8 | "financial reversals/corrections strictly require online server authorization" |
| Architecture AD-6 rule 1/2/9 | dual-layer "unconditionally enforce … permission requirements"; "all 14 permission toggles" |
| EXPERIENCE.md IA row, Credit Details, Permission-Aware UI | `requestCorrections` proposal gate; "Actions RBAC-gated"; "Server-side enforcement; UI hides but never gates alone" |
| AGENTS.md | "14-permission catalog must be enforced on both client … and server (PostgreSQL RLS)" |
| spec 5.6 | frozen "`requestCorrections` required to propose (screen + DAO)" |
| settle-button spec | frozen `recordPayments` bullets not amended despite the 2026-11-26 change-log row |
| sprint-status.yaml | no action item recording this decision |

### 2.4 Technical Impact

- **Code:** already implemented in the working tree (uncommitted). No further code change proposed by this document.
- **Schema / migrations:** none.
- **Deployment:** none.
- **Tests:** already cover the allow-all path (cashier submits proposal; no-permission payment actor seeded). The RBAC denial matrix in Story 7.4 will need its scope reduced from 14 to 12 toggles when that gate is re-run.
- **Security posture:** weakened by design for two actions; documented as an accepted risk with no server-side compensating control.

---

## 3. Recommended Approach

**Selected: Option 1 — Direct Adjustment (document-only reconciliation).**

| Option | Verdict | Reasoning |
|---|---|---|
| 1. Direct adjustment | **Viable** | Code is done and green. Only artifact text is stale. Effort **Low**, risk **Low** (docs), no timeline impact. |
| 2. Rollback | Not viable | Reverting the ungating contradicts the human's explicit decision; rework cost with no benefit. |
| 3. MVP review | Not viable | MVP scope and goals unchanged; no requirement is removed, only an enforcement control is relaxed. |

**MVP impact:** none. All 33 FRs remain in scope; FR-6 keeps its 14-permission catalog, with two toggles marked non-enforcing in v1.

**Scope classification: Minor** — document edits plus one tracking-file update, executed directly by the Developer/PO.

---

## 4. Detailed Change Proposals

### 4.1 PRD — `prds/prd-credit_system-2026-10-13/prd.md`

**CC-1 — FR-6 Consequences (line 241–242)**

OLD
```
   - Attempting any action without the corresponding permission toggle enabled is blocked on the server side with a generic permission denied response that does not reveal sensitive record data.
   - The catalog contains exactly 14 operational permissions; no unauthorized staff actions are permitted outside assigned toggles.
```
NEW
```
   - The catalog contains exactly 14 operational permissions and remains the single source of permission identities.
   - **Non-enforcing toggles (v1 amendment, 2026-11-26):** `Record Payments` and `Request Corrections` remain in the catalog and remain assignable in Staff Management, but they do not gate the actions they name. Recording a payment, submitting a payment correction, and proposing a balance adjustment are permitted to every active account; only an inactive/deactivated account is rejected.
   - For every other permission, attempting an action without the corresponding toggle enabled is blocked with a generic permission denied response that does not reveal sensitive record data.
```
*Rationale:* the shipped behaviour no longer blocks those two actions; the catalog and the other 12 gates are unchanged.

**CC-2 — FR-21 (line 452 and 459)**

OLD (consequence)
```
Counter Staff with payment recording permissions can record cash payments against an active or overdue credit that has been confirmed as disbursed.
```
NEW
```
Any active Counter Staff account can record cash payments against an active or overdue credit that has been confirmed as disbursed (2026-11-26: `Record Payments` no longer gates payment recording).
```
OLD (business rules)
```
* **Business Rules & Permissions:** Requires `Record Payments` permission.
```
NEW
```
* **Business Rules & Permissions:** Any active account; no `Record Payments` gate (2026-11-26 amendment). Deactivated accounts are rejected.
```

**CC-3 — FR-22 (lines 484 and 501)**

OLD
```
      - **Staff-proposed, owner-approved adjustment:** Counter Staff holding `requestCorrections` may *propose* a debit or credit adjustment
```
NEW
```
      - **Staff-proposed, owner-approved adjustment:** Any active Counter Staff account may *propose* a debit or credit adjustment (2026-11-26: `Request Corrections` no longer gates the proposal)
```
OLD
```
* **Business Rules & Permissions:** Enforced system-wide across all financial services. Reversals require `Request Corrections` (staff) and `Approve Corrections` (owner); staff-proposed adjustments require `Request Corrections` (staff proposal) and `Approve Corrections` (owner approval, or Shop Owner direct execution); manual adjustments executed directly by a Shop Owner require the Shop Owner role.
```
NEW
```
* **Business Rules & Permissions:** Enforced system-wide across all financial services. Reversals and staff-proposed adjustments require no staff-side permission — any active account may request or propose (2026-11-26 amendment). `Approve Corrections` (owner approval) is still required, as is the Shop Owner role for direct execution.
```

**CC-4 — FR-33 (line 670)**

OLD
```
   - **RBAC Matrix Verification:** Automated test suite verifies all 14 permission toggles, ensuring that unprivileged accounts are blocked from unauthorized operations (e.g. approving corrections, viewing financial summaries, confirming item handovers).
```
NEW
```
   - **RBAC Matrix Verification:** Automated test suite verifies the 12 enforcing permission toggles (`Record Payments` and `Request Corrections` are non-enforcing in v1 per FR-6), ensuring that unprivileged accounts are blocked from unauthorized operations (e.g. approving corrections, viewing financial summaries, confirming item handovers).
```

**CC-5 — Glossary "Counter Staff" (line 140)**

OLD
```
* **Counter Staff:** An operational employee authorized by the Shop Owner to perform day-to-day counter tasks (customer intake, collateral logging, payment recording, receipt printing, item handover) based on assigned permissions.
```
NEW
```
* **Counter Staff:** An operational employee authorized by the Shop Owner to perform day-to-day counter tasks (customer intake, collateral logging, payment recording, receipt printing, item handover) based on assigned permissions. *(2026-11-26 amendment: payment recording, correction requests and balance-adjustment proposals are available to every active staff account; all other listed tasks remain permission-gated.)*
```

---

### 4.2 Epics — `epics.md`

**CC-6 — FR-6 summary (line 32)**

OLD
```
* **FR-6:** Granular 14-Permission RBAC Catalog (Explicit unmodifiable catalog: `registerCustomers`, `viewCustomers`, `viewSensitiveCustomerData`, `createCredits`, `confirmCreditDisbursement`, `recordPayments`, `viewAndReprintReceipts`, `viewOverdueCredits`, `recordCustomerNotes`, `requestCorrections`, `approveCorrections`, `confirmCollateralReturn`, `viewFinancialReports`, `viewAuditLogs`).
```
NEW
```
* **FR-6:** Granular 14-Permission RBAC Catalog (Explicit unmodifiable catalog: `registerCustomers`, `viewCustomers`, `viewSensitiveCustomerData`, `createCredits`, `confirmCreditDisbursement`, `recordPayments`, `viewAndReprintReceipts`, `viewOverdueCredits`, `recordCustomerNotes`, `requestCorrections`, `approveCorrections`, `confirmCollateralReturn`, `viewFinancialReports`, `viewAuditLogs`). *(2026-11-26 amendment: `recordPayments` and `requestCorrections` remain in the catalog but no longer gate payment recording, correction requests, or balance-adjustment proposals — every active account may perform those actions.)*
```

**CC-7 — AD-6 summary (line 75)**

OLD
```
* **AD-6 (RBAC & Audit Immutability):** 14-permission catalog enforced on client and server.
```
NEW
```
* **AD-6 (RBAC & Audit Immutability):** 14-permission catalog retained; 12 toggles enforced on client and server, with `recordPayments`/`requestCorrections` non-enforcing in v1 (2026-11-26).
```

**CC-8 — Epic 5 architecture trace (line 206)**

OLD
```
AD-6 (Correction permissions & audit logging)
```
NEW
```
AD-6 (Approval-only correction permissions & audit logging; request-side toggles non-enforcing in v1)
```

**CC-9 — Story 5.1 AC (line 1072)**

OLD
```
**Given** an authenticated user with `recordPayments` permission on the payment screen for a disbursed credit
```
NEW
```
**Given** any active authenticated user on the payment screen for a disbursed credit (2026-11-26: `recordPayments` no longer gates payment recording)
```

**CC-10 — Story 5.5 AC (line 1200)**

OLD
```
**When** Counter Staff with `requestCorrections` permission selects *Request Correction*
```
NEW
```
**When** any active Counter Staff account selects *Request Correction* (2026-11-26: `requestCorrections` no longer gates the request)
```

**CC-11 — Story 5.6 AC (line 1240)**

OLD
```
**Given** an active disbursed credit with a positive outstanding balance and Counter Staff holding `requestCorrections` (or a Shop Owner)
```
NEW
```
**Given** an active disbursed credit with a positive outstanding balance and any active Counter Staff account (or a Shop Owner) — 2026-11-26: `requestCorrections` no longer gates the proposal
```

**CC-12 — Story 1.8 offline AC (line 532)**

OLD
```
**And** sensitive operations (staff administration, permission changes, financial reversals/corrections) strictly require online server authorization and are blocked while offline
```
NEW
```
**And** sensitive operations (staff administration, permission changes, financial reversal/correction **approvals**) strictly require online server authorization and are blocked while offline
```
*Rationale:* correction *requests* and payment recording are not offline-locked by the shipped implementation; only approvals are high-risk.

**CC-13 — Story 7.4 (lines 1518 and 1529)**

OLD
```
I want automated security test suites that attempt cross-tenant attacks and verify all 14 RBAC permission toggles, running as mandatory CI gates on every build,
```
NEW
```
I want automated security test suites that attempt cross-tenant attacks and verify the enforcing RBAC permission toggles (12 of 14 in v1), running as mandatory CI gates on every build,
```
OLD
```
**When** tests iterate across all 14 granular permission toggles
```
NEW
```
**When** tests iterate across the 12 enforcing granular permission toggles (`recordPayments` and `requestCorrections` are non-enforcing in v1 per FR-6)
```

---

### 4.3 Architecture — `architecture/architecture-credit_system-2026-10-14/ARCHITECTURE-SPINE.md`

**CC-14 — AD-6, new rule 2a after the catalog (after line 292)**

INSERT after rule 1:
```
   2a. **v1 Non-Enforcing Toggle Exception (2026-11-26):**
       - `recordPayments` and `requestCorrections` are retained in the catalog but are **non-enforcing**. Payment recording, payment-correction requests, and balance-adjustment proposals are permitted to every active account, on the client and in the local DAOs; only `isActive` is checked (`PermissionDeniedException` for deactivated accounts).
       - Tenant isolation is unaffected and remains enforced on every query. Approval and governance actions (`approveCorrections`, Shop Owner extensions/closure, disbursement, collateral return, reports, audit) remain fully gated.
       - **Accepted risk:** there is no compensating server-side permission check for these two actions in v1; PostgreSQL RLS scopes by tenant only. This is a recorded human decision, not an implementation drift.
```

**CC-15 — AD-6 rule 2 server bullet (line 295)**

OLD
```
     - **Server (Data / API):** The server and PostgreSQL Row-Level Security unconditionally enforce tenant isolation and permission requirements on every API request, export generation, image access, and database mutation. Client-side checks are treated strictly as presentation conveniences, never as security boundaries.
```
NEW
```
     - **Server (Data / API):** The server and PostgreSQL Row-Level Security unconditionally enforce tenant isolation on every API request, export generation, image access, and database mutation, and enforce permission requirements for the 12 enforcing toggles. The two non-enforcing toggles are the documented v1 exception in rule 2a. Client-side checks are treated strictly as presentation conveniences, never as security boundaries.
```

**CC-16 — AD-6 rule 9 verification bullet (line 350)**

OLD
```
        - Denial of unauthorized actions across all 14 permission toggles.
```
NEW
```
        - Denial of unauthorized actions across the 12 enforcing permission toggles; allow-all coverage for the two non-enforcing toggles (`recordPayments`, `requestCorrections`).
```

---

### 4.4 UX — `ux-designs/ux-credit_system-2026-11-05/EXPERIENCE.md`

**CC-17 — Information Architecture, Balance Adjustment Proposal row (line 33)**

OLD
```
| Balance Adjustment Proposal | Credit Details / settle flow | Staff (`requestCorrections`) proposes debit/credit adjustment with mandatory reason; posts only on Shop Owner approval (`approveCorrections`); payments locked on that credit while pending; owner may also execute directly |
```
NEW
```
| Balance Adjustment Proposal | Credit Details / settle flow | Any active staff account proposes debit/credit adjustment with mandatory reason; posts only on Shop Owner approval (`approveCorrections`); payments locked on that credit while pending; owner may also execute directly |
```

**CC-18 — Credit Details component pattern (line 49)**

OLD
```
Actions RBAC-gated: Record Payment (hidden/disabled when correction-pending lock active — lock banner shown instead), Confirm Disbursement (only in Pending Disbursement), Reprint Ticket, Correction Request, Balance Adjustment (staff-propose → owner-approve; blocked while an adjustment proposal is pending; owner may execute directly).
```
NEW
```
Actions: Record Payment and Correction Request (available to every active account; Record Payment hidden/disabled when correction-pending lock active — lock banner shown instead), Confirm Disbursement (only in Pending Disbursement), Reprint Ticket, Balance Adjustment (any active staff proposes → owner approves; blocked while an adjustment proposal is pending; owner may execute directly).
```

**CC-19 — Permission-Aware UI (lines 112–113)**

OLD
```
### Permission-Aware UI
14 toggles drive visibility/actions. Unauthorized users see masked PII and no action buttons. Server-side enforcement; UI hides but never gates alone.
```
NEW
```
### Permission-Aware UI
14 toggles are retained; 12 drive visibility/actions. `recordPayments` and `requestCorrections` are non-enforcing in v1 (2026-11-26): payment recording, correction requests and adjustment proposals are offered to every active account. Unauthorized users still see masked PII and no action buttons for the enforcing permissions. Server-side enforcement covers tenant isolation and the 12 enforcing toggles; the two exceptions are a documented accepted risk, not UI-only enforcement.
```

---

### 4.5 Project Context — `AGENTS.md`

**CC-20 — Critical Rules, permissions bullet**

OLD
```
- `core/permissions/` — **14-permission catalog** must be enforced on both client (Riverpod selectors) and server (PostgreSQL RLS).
```
NEW
```
- `core/permissions/` — **14-permission catalog**, with 12 enforcing on client (Riverpod selectors) and server (PostgreSQL RLS). `recordPayments` and `requestCorrections` are non-enforcing in v1 (2026-11-26 decision): payment recording, correction requests and adjustment proposals are open to every active account.
```

---

### 4.6 Tracking — `implementation-artifacts/sprint-status.yaml`

**CC-21 — append action item under `action_items:`**

```yaml
  - epic: 5
    action: "Correct Course 2026-11-26: settle/payment/correction-request/propose-adjustment actions enabled for every active role (recordPayments and requestCorrections ungated in UI and DAOs); planning artifacts reconciled — see sprint-change-proposal-2026-11-26.md"
    owner: "Product Owner / Developer"
    status: open
```

---

### 4.7 Implementation Specs

**CC-22 — `spec-5-6-staff-proposed-owner-approved-balance-adjustments-partial-forgiveness.md`**

OLD (line 37)
```
- `requestCorrections` required to propose (screen + DAO); only Shop Owner (`approveCorrections`) approves/rejects or executes directly.
```
NEW
```
- Any active account may propose (screen + DAO) — 2026-11-26 amendment: `requestCorrections` is non-enforcing; only Shop Owner (`approveCorrections`) approves/rejects or executes directly.
```
OLD (line 50, HAPPY_PATH row)
```
| HAPPY_PATH | Disbursed active credit; staff `requestCorrections` | Profile card + settle/payment entries offer Request Balance Adjustment; proposal posts `pending_approval`, lock on that credit | N/A |
```
NEW
```
| HAPPY_PATH | Disbursed active credit; any active staff account | Profile card + settle/payment entries offer Propose adjustment; proposal posts `pending_approval`, lock on that credit | N/A |
```
Add a Spec Change Log row:
```
| 2026-11-26 | Human decision: proposals are open to every active account; `requestCorrections` is non-enforcing (screen + DAO). Approval remains owner-only. |
```

**CC-23 — `spec-credit-settle-button-customer-profile.md` frozen block alignment**

The spec already carries a 2026-11-26 change-log row, but its frozen block still states the old gates. Align it:

| Line | OLD | NEW |
|---|---|---|
| 18 (Approach) | `Gated by `recordPayments`, mirroring the draft-agreement action's per-card presentation.` | `Available to every active account (2026-11-26); the per-card presentation mirrors the draft-agreement action.` |
| 24 (Always) | `... offered on every credit card (disbursed or not) for a `recordPayments` holder, per the human's 2026-11-18 visibility restore.` | `... offered on every credit card (disbursed or not) for every active account (2026-11-26), per the human's 2026-11-18 visibility restore.` |
| 25 (Always) | `- Hidden unless the actor is active and holds `recordPayments`.` | `- Hidden unless the actor is active (no permission gate, 2026-11-26).` |
| 26 (Always) | `... every card for a `recordPayments` holder per the human's 2026-11-18 visibility restore ...` | `... every card for every active account per the human's 2026-11-18 visibility restore ...` |
| 28 (Always) | `**Request Balance Adjustment** (Story 5.6 forgiveness; only when `requestCorrections` and no pending correction)` | `**Propose adjustment** (Story 5.6 forgiveness; only when no pending correction)` |
| 34 (Never) | `No new permission, no ledger/DAO/schema changes, no new settlement semantics.` | `No new permission, no ledger/schema changes, no new settlement semantics; the 2026-11-26 ungating removed the `recordPayments` check from `PaymentDao.recordPayment`.` |
| 44 (Matrix) | `| NO_PERMISSION | Actor lacks `recordPayments`, or account inactive | No Settle action shown | N/A |` | `| NO_PERMISSION | Account inactive | No Settle action shown | N/A |` |
| 76 (AC) | `- Given an actor without `recordPayments`, or an inactive account, then no Settle action is shown.` | `- Given an inactive account, then no Settle action is shown.` |

---

## 5. Implementation Handoff

**Scope: Minor.**

| Recipient | Responsibility |
|---|---|
| Developer / PO (same agent run) | Apply CC-1 … CC-23 as text edits. No code change, no migration, no test change. |
| Developer | Commit the already-implemented ungating bundle with the artifact amendments so code and planning state agree. |
| QA / TEA | When Story 7.4's gate is next executed, scope the RBAC denial matrix to the 12 enforcing toggles and add allow-all coverage for the two exceptions. |

**Sequencing:** artifacts first (this proposal), then commit code + docs together. `bmad-project-context` should be re-run only if AGENTS.md drifts further.

**Success criteria.**
1. No planning artifact claims `recordPayments`/`requestCorrections` gate payment recording, correction requests, or adjustment proposals.
2. All remaining permission claims are still accurate (approval, extension, disbursement, collateral return, reports, audit, PII).
3. `flutter analyze` clean and the customers test suites green.
4. `sprint-status.yaml` carries the decision as an open action item.

**Explicit non-goals.** Reintroducing a server-side permission control, changing the 14-permission catalog membership, or altering tenant isolation.

---

## Approval

- [x] Approved as written — batch mode, applied 2026-11-26
- [ ] Approved with edits (list below)
- [ ] Rejected

Approved by: Raheek  Date: 2026-11-26

## Application Log

All 23 proposals were applied on 2026-11-26.

| File | Proposals |
|---|---|
| `prds/prd-credit_system-2026-10-13/prd.md` | CC-1 … CC-5 |
| `epics.md` | CC-6 … CC-13, plus the FR-33 summary line (line 64) |
| `architecture/architecture-credit_system-2026-10-14/ARCHITECTURE-SPINE.md` | CC-14 … CC-16 |
| `ux-designs/ux-credit_system-2026-11-05/EXPERIENCE.md` | CC-17 … CC-19 |
| `AGENTS.md` | CC-20 |
| `implementation-artifacts/sprint-status.yaml` | CC-21 |
| `implementation-artifacts/spec-5-6-...partial-forgiveness.md` | CC-22, extended to the Code Map / Tasks / AC / Implementation Notes |
| `implementation-artifacts/spec-credit-settle-button-customer-profile.md` | CC-23, plus the HAPPY_PATH matrix row |

**Verification after application:** `flutter analyze` → `No issues found!`; no remaining `recordPayments`/`requestCorrections` gate claims in the planning artifacts.

**Residual drift noted, deliberately not changed:**
- The Story 5.6 spec still calls the action "Request Balance Adjustment" in places where the shipped UI label is "Propose adjustment".
- `deferred-work.md` keeps its historical entry describing the old "`recordPayments` holder" wording (it records past state, not current intent).
- `architecture/.../.memlog.md` retains its original planning constraint note (append-only memory log).

