---
title: 'Sprint Change Proposal — Restore Mandatory Per-Item Photographs & Owner Exception Workflow'
date: '2026-11-26'
project: 'credit_system'
trigger: 'Mandatory per-item photograph gate and owner exception workflow are declared acceptance criteria but absent from the current code and tests'
status: 'approved 2026-11-26 by Raheek'
scope_classification: 'Moderate'
---

# Sprint Change Proposal — Restore Mandatory Per-Item Photographs & Owner Exception Workflow

## 1. Issue Summary

**Trigger:** The mandatory photograph workflow for item receipts is frozen in the planning artifacts but is not present in the current collateral-registration path. The exact validation message `"Every item receipt must have at least one photograph."` is declared at `epics.md:825` and `epics.md:1614`; `epic-8-context.md:18,30,43` explicitly says the behaviour must be preserved; and `deferred-work.md:105-107` records the workflow as removed by pre-existing in-flight rework.

**Issue type:** Failed approach / implementation gap discovered during retrospective analysis. This is **not** an approved scope change. The 2026-11-09 change proposal made item attachment optional but deliberately retained the per-item photo rule (`sprint-change-proposal-2026-11-09.md:56,66,67,159,184,203,214-220,236,280`).

**Evidence:**
- Declared ACs: `epics.md:803-833` (Story 3.2), `epics.md:837-866` (Story 3.3), `epics.md:1612-1622` (Story 8.1).
- Frozen context: `epic-8-context.md:18,30,43`; `spec-8-1-optional-item-receipts-origination-and-terminology.md:22,24`.
- PRD: FR-15 at `prd.md:348-359` requires at least one photograph for every attached item receipt with an owner-only exception; UJ-1 at `prd.md:62-69` includes item photos and the exception path.
- Brief release gate: `brief.md:189` requires photographs by default with explicit authorisation, reason, and immutable audit for exceptions; `brief.md:217` places this in MVP scope.
- Retrospectives: `epic-3-retro-2026-11-26.md:35,36,45,46,50,59,86`; `epic-8-retro-2026-11-26.md:37,62,83`.
- Current implementation evidence: `collateral_registration_screen.dart:154-176` creates an item with no photo gate; `test/widget/features/collateral/collateral_registration_screen_test.dart:229` registers without a photo. `deferred-work.md:105-107` records the removed workflow and unresolved decision.

**Problem statement:** Because the per-item photo gate, owner exception workflow, and forensic metadata path are absent, item-backed credits can be created without the dispute-evidence control required by FR-15. Keeping the current behaviour while leaving the ACs unchanged creates a permanent contradiction between declared scope, shipped code, and retrospective status.

---

## 2. Impact Analysis

### 2.1 Epic impact

- **Epic 3 — reopened to `in-progress`.** Stories 3.2 and 3.3 remain historically `done`, but their declared behaviour is missing. A new Story 3.6 restores it without rewriting history.
- **Epic 8 — unchanged.** Story 8.1's photo AC at `epics.md:1612-1614` remains in force and is revalidated by Story 3.6. Epic 8 itself remains `done`.
- **Epic 2 — unaffected.** Customer-photo Stories 2.2/2.3 are a separate requirement set (`prd.md:274-286`, `epics.md:611-674`) and are not part of this narrow change.
- **Other epics — unaffected.** Zero-item optionality (`epics.md:1595-1603,1616-1618`), custody FSM (`ARCHITECTURE-SPINE.md:148-159`), and audit immutability (`ARCHITECTURE-SPINE.md:330-344`) remain as declared.
- **Sequencing:** No resequencing. Story 3.6 depends on existing completed Stories 3.1, 3.2, 3.3, 4.1, and 1.7.

### 2.2 Story impact

| Story | Impact |
|---|---|
| **New Story 3.6** | Added to `epics.md`; registered as `backlog` in `sprint-status.yaml`. Governs restoration of the gate, exception workflow, owner guard, audit event, and metadata-only storage. |
| **Story 3.2** | No AC text change. Behaviour restored by Story 3.6. |
| **Story 3.3** | No AC text change. Exception request/approval behaviour restored by Story 3.6. |
| **Story 8.1** | No AC text change. The exact-message AC is revalidated by Story 3.6; zero-item ACs remain unaffected. |
| **Stories 2.2/2.3** | Explicitly out of scope; customer-photo restoration is tracked separately. |

### 2.3 Artifact conflicts

| Artifact | Finding |
|---|---|
| `prd.md:348-359` | FR-15 already mandates the behaviour. **No change required** under Path A. |
| `epics.md:823-825,845-862,1612-1622` | ACs already mandate the behaviour. **No AC text changes**; only the new Story 3.6 is added. |
| `sprint-change-proposal-2026-11-09.md:56,66,67,159,184,203,214-220,236,280` | Optional item attachment is already change-controlled. It explicitly retains the per-item photo rule, so there is no conflict to reconcile. |
| `ARCHITECTURE-SPINE.md:213-264` | AD-5 already defines compression, metadata-only persistence, sandboxed storage, private object storage, and signed URLs ≤15 minutes. **No architecture change required**; Story 3.6 must conform to it. |
| `ARCHITECTURE-SPINE.md:277-292,310` | Fixed 14-permission catalog and owner role for photo-exception approvals. **No new permission**; reuse the owner role boundary. |
| `ARCHITECTURE-SPINE.md:324,330-344` | Mandatory business reason for exceptions and immutable audit. **No change required**; Story 3.6 must emit Category 3 events through the canonical audit writer. |
| `DESIGN.md:165,167`; `EXPERIENCE.md:48,54,61,87-88,91` | UX spines already describe mandatory indicators, preview/retake, exception states, and photo-assisted handover. **No UX text change required**. |
| `deferred-work.md:105-107` | Currently records an open either/or decision. Must be reconciled to the restoration decision. |
| `remediation-priority-plan-2026-11-26.md:43,49` | Currently names this as the first open decision. Must record the decision while keeping items 22/33/136 open until implementation passes. |
| `sprint-status.yaml:33,61-67,105` | Must reopen Epic 3, register Story 3.6 as `backlog`, add an action item, and bump `last_updated`. |

### 2.4 Technical impact

- **No new permission.** Use the existing Shop Owner role boundary for exception approval (`ARCHITECTURE-SPINE.md:310`).
- **No schema migration is mandated by this proposal.** `collateral_items_table.dart:62-66` already has nullable photo metadata columns, and `collateral_photo_exception_dao.dart:107-188` already supports exception persistence and consumption; implementation must verify and reuse these rather than duplicate them.
- **Photo storage must remain metadata-only** (`ARCHITECTURE-SPINE.md:228-244`): path, SHA-256, size, MIME type, captured-by, captured-at, upload status. Raw bytes must not enter SQLite or PostgreSQL.
- **Signed URLs** must remain tenant-bound and valid for ≤15 minutes (`ARCHITECTURE-SPINE.md:249-251`).
- **Audit:** Category 3 must be emitted on exception request/approve/reject through the single authoritative audit writer; payload must include actor, tenant, shop, item, reason, decision, and timestamp. Audit records remain append-only.
- **Offline:** Exception approval is a governance action and should remain blocked offline under the high-risk action rule (`ARCHITECTURE-SPINE.md:348-350`).
- **Testing:** Requires widget tests for exact message and preview/retake, DAO tests for single-use exception consumption and audit payload, owner-guard negative tests, zero-item regression, and tenant-bound signed-URL/metadata-only tests.

---

## 3. Recommended Approach

**Selected: Option 1 — Direct Adjustment.** Keep all declared PRD, epic, UX, and architecture ACs unchanged; add Story 3.6 to reopened Epic 3 and implement the missing behaviour there.

Alternatives considered:

| Option | Assessment |
|---|---|
| **Option 2 — Rollback** | Not viable. Rolling back completed Stories 3.2/3.3 would erase useful schema/DAO work and would not resolve the missing gate. Reuse the existing exception DAO and photo columns instead. |
| **Option 3 — PRD/MVP review (descope)** | Viable only with broad amendment churn: PRD FR-15/UJ-1, brief release gate, Stories 3.2/3.3/8.1, UX spines, architecture AD-5, specs, retros, and backlog. It would remove a dispute-evidence control and contradict the 2026-11-09 decision. Not recommended. |
| **Hybrid** | Not needed. Zero-item optionality is already change-controlled and should remain untouched. |

**Rationale:** Path A preserves stakeholder-approved scope, avoids weakening forensic evidence for custody disputes, and confines the change to one implementation story plus reconciliation of three analysis artifacts. Governance risk is low because no permission or audit contract changes; technical risk is moderate because the UI, DAO, storage, and audit paths must be reconnected and proven by tests.

**Effort:** Medium–High (one bounded story spanning presentation, DAO, storage, audit, and tests).  
**Risk:** Low–Medium (execution risk; governance risk low).  
**Timeline impact:** One backlog story; no milestone or epic-order resequencing.

---

## 4. Detailed Change Proposals

All four proposals below were reviewed and approved individually by Raheek on 2026-11-26 under incremental mode. They were applied after full proposal approval on 2026-11-26.

| # | Artifact | Change | Approval |
|---:|---|---|---|
| 1 | `planning-artifacts/epics.md` | Insert Story 3.6 after Story 3.5; all existing ACs unchanged | Approved |
| 2 | `implementation-artifacts/sprint-status.yaml` | `epic-3: in-progress`; add Story 3.6 as `backlog`; append a `done` Correct Course action item without shifting plan IDs; bump `last_updated` | Approved |
| 3 | `implementation-artifacts/deferred-work.md` | Replace unresolved photo-rule entry with restoration decision | Approved |
| 4 | `implementation-artifacts/remediation-priority-plan-2026-11-26.md` | Record W0 decision; keep items 22/33/136 open until Story 3.6 passes | Approved |

### 4.1 `epics.md` — add Story 3.6

**OLD:**
```md
* **Testing Guidance:** Integration test asserting counter staff cannot execute administrative closures or set items to Exception/Held; test verifying credit transitions to `Closed (Collateral Exception)` while preserving `exceptionHeld` item states; audit verification.

---
```

**NEW:**
```md
* **Testing Guidance:** Integration test asserting counter staff cannot execute administrative closures or set items to Exception/Held; test verifying credit transitions to `Closed (Collateral Exception)` while preserving `exceptionHeld` item states; audit verification.

### Story 3.6: Restore Mandatory Per-Item Photographs & Owner Exception Workflow

As Counter Staff and a Shop Owner,  
I want every attached item receipt to have at least one photograph, with a documented owner-approved exception when capture is impossible,  
So that custody handovers and dispute resolution have objective intake evidence without blocking zero-item credits.

**Acceptance Criteria:**

**Given** a credit origination request with one or more attached item receipts  
**When** any attached item receipt has no photograph and no approved exception  
**Then** submission is blocked with exactly `"Every item receipt must have at least one photograph."`  
**And** zero-item credit origination and zero-item settlement status remain unaffected (`epics.md:1595-1603`, `epics.md:1616-1618`).

**Given** an item receipt that cannot be photographed due to equipment failure or physical constraint  
**When** Counter Staff submits a missing-photo exception with a mandatory, non-empty business reason  
**Then** the item and parent credit submission are held in `Pending Owner Approval`  
**And** finalization remains blocked until a Shop Owner approves or rejects the exception.

**Given** a pending collateral photo exception  
**When** a user without the Shop Owner role attempts to approve, reject, or self-approve it  
**Then** the action is denied.

**Given** a Shop Owner approves or rejects a collateral photo exception  
**When** the decision is persisted  
**Then** approval unblocks the item-submission gate once and rejection keeps submission blocked  
**And** an immutable Category 3 audit event records requester, reviewer, item, reason, decision, tenant, and timestamps.

**Given** a captured, attached collateral photograph  
**When** it is stored  
**Then** only metadata (path, SHA-256 hash, size, MIME type, captured-by, captured-at, upload status) is persisted in relational tables  
**And** raw image bytes are never stored in SQLite or PostgreSQL  
**And** viewing requires an authenticated, tenant-bound request returning a signed URL valid for ≤15 minutes.

* **Traceability:** FR-14, FR-15, FR-31 (Category 3), AD-3, AD-5, AD-6; revalidates Epic 8 Story 8.1 AC at `epics.md:1612-1614`.
* **Dependencies:** Story 3.1, Story 3.2, Story 3.3, Story 4.1, Story 1.7. Stories 3.2/3.3 remain `done` historically; this story restores their missing behaviour.
* **Testing Guidance:** Widget test for exact missing-photo message and preview/retake; exception-request, owner-guard, and rejection tests; DAO tests for single-use exception consumption and Category 3 audit payload; zero-item regression; tenant-bound signed-URL and metadata-only storage tests.

---
```

**Justification:** Restores the declared control without amending frozen ACs or rewriting completed story history.

### 4.2 `sprint-status.yaml` — reopen Epic 3 and register Story 3.6

**OLD:**
```yaml
  epic-3: done
  3-1-multi-item-collateral-relational-schema-decimal-weight-calib: done
  3-2-mandatory-collateral-photographic-capture-forensic-inspectio: done
  3-3-collateral-photo-missing-exception-request-shop-owner-overri: done
  3-4-decoupled-per-item-custody-state-machine-physical-handover-v: done
  3-5-collateral-exception-state-shop-owner-administrative-closure: done
  epic-3-retrospective: done
```

**NEW:**
```yaml
  epic-3: in-progress
  3-1-multi-item-collateral-relational-schema-decimal-weight-calib: done
  3-2-mandatory-collateral-photographic-capture-forensic-inspectio: done
  3-3-collateral-photo-missing-exception-request-shop-owner-overri: done
  3-4-decoupled-per-item-custody-state-machine-physical-handover-v: done
  3-5-collateral-exception-state-shop-owner-administrative-closure: done
  3-6-restore-per-item-photo-gate-and-owner-exception-workflow: backlog
  epic-3-retrospective: done
```

**OLD:**
```yaml
  - epic: 1
    action: "Complete remaining Acceptance Criteria for Story 1.1 (Drift SQLite and
      PostgreSQL minor unit mapping layers)"
    owner: "Developer"
    status: done
  - id: "epic-1-retro-item-5-move-jwt-signing-to-a-server-held-secret"
```

**NEW:**
```yaml
  - epic: 1
    action: "Complete remaining Acceptance Criteria for Story 1.1 (Drift SQLite and
      PostgreSQL minor unit mapping layers)"
    owner: "Developer"
    status: done
  - epic: 3
    action: "Correct Course 2026-11-26-photo-rule: decision applied; mandatory
      per-item photograph gate and owner exception workflow restored via Story 3.6;
      see sprint-change-proposal-2026-11-26-photo-rule.md"
    owner: "Product Owner / Developer"
    status: done
  - id: "epic-1-retro-item-5-move-jwt-signing-to-a-server-held-secret"
```

**Also:** change `last_updated: 11-26-2026 23:38` to the actual approval timestamp. The new action item is appended after the existing non-retro entries and marked `done` so the synthetic `preexisting-1..3` IDs and excluded ID 4 used by the 145-item remediation plan remain stable; implementation is tracked by Story 3.6, not by a new open action item.

**Justification:** Follows the Story 5.6 precedent: adding a backlog story reopens the containing epic and records an action item without closing or renumbering retrospective work.

### 4.3 `deferred-work.md` — resolve the photo-rule debt entry

**OLD:**
```md
- source_spec: `spec-collateral-registration-returns-to-credit-origination.md`
  summary: The mandatory Story 3.2 per-item photograph workflow (compression, storage, SHA-256 verification, mandatory photo gate) and photo-exception workflow are removed from collateral registration.
  evidence: The baseline's `collateral_registration_screen.dart` carried the photo UI; the current tree — pre-existing in-flight rework predating this story — registers with no photo and no owner-approved exception, while `epics.md` FR-15 and frozen Stories 3.2/3.3 specs still mandate them, and `spec-8-1` says "Preserve per-item photo behavior". Needs a correct-course decision on whether the photo workflow is retired and the planning artifacts amended. Surfaced during settlement of spec-collateral-registration-returns-to-credit-origination.md review.
```

**NEW:**
```md
- source_spec: `spec-collateral-registration-returns-to-credit-origination.md`
  summary: RESOLVED 2026-11-26 — the mandatory Story 3.2 per-item photograph workflow (capture, compression, storage, SHA-256 verification, exact-gate message) and owner exception workflow are restored, not retired; implementation is tracked as Story 3.6 in reopened Epic 3.
  evidence: Correct Course decision recorded in `sprint-change-proposal-2026-11-26-photo-rule.md`. Planning artifacts remain in force (`prd.md:348-359`, `epics.md:803-866,1612-1622`, `epic-8-context.md:18,30,43`); the 2026-11-09 proposal makes item receipts optional but explicitly retains the per-item photo rule (`sprint-change-proposal-2026-11-09.md:56,66,67,159,184,203,214-220,236,280`). No code fix was applied by this change proposal.
```

**Justification:** Removes the open either/or decision while preserving the historical evidence of how the gap was discovered.

### 4.4 `remediation-priority-plan-2026-11-26.md` — record the W0 decision

**OLD:**
```md
| Photo rule and exception workflows — restore or formally descope across customer/collateral/Epic 8 | 22, 33, 136 |
```

**NEW:**
```md
| Photo rule and exception workflows — DECIDED 2026-11-26: restore via Story 3.6; customer-photo exceptions remain separate | 22, 33, 136 |
```

**OLD:**
```md
**Recommended first decision:** the per-item photo rule. It appears as a declared AC in Epic 3 and Epic 8 (`epics.md:1614`), as required behaviour in `epic-8-context.md:18,30,43`, and as unresolved removal debt in `deferred-work.md:105-107`. Items **22**, **33** and **136** must be resolved together so they cannot contradict each other.
```

**NEW:**
```md
**First decision — resolved 2026-11-26:** the per-item photo rule is restored, not descoped (`sprint-change-proposal-2026-11-26-photo-rule.md`). The rule remains a declared AC in Epic 3 and Epic 8 (`epics.md:825,1614`) and required behaviour in `epic-8-context.md:18,30,43`; implementation is tracked by Story 3.6 and the existing items **22**, **33**, **136** remain open until that story passes review. Customer-photo exception work remains separate.
```

**Justification:** Keeps the 145-item plan accurate without changing counts, statuses, owners, or wave assignments.

---

## 5. Implementation Handoff

**Scope classification: Moderate.** This is backlog reorganization plus a bounded implementation story. No fundamental replan is required because PRD MVP scope, permissions, audit taxonomy, and architecture decisions are unchanged.

### Handoff recipients

1. **Developer (`bmad-build`)** — implement Story 3.6: restore capture/upload with pre-save preview and compression; enforce the exact missing-photo message for attached item receipts; restore exception request with mandatory reason; enforce owner-only approval/rejection and single-use consumption; emit Category 3 audit events; persist metadata only; bind photo access to authenticated tenant with signed URLs ≤15 minutes; keep zero-item origination and settlement unaffected.
2. **Product Owner** — confirm closure mapping for retrospective items **22**, **33**, and **136** only after Story 3.6 passes review; confirm that customer-photo restoration remains a separate workstream.
3. **Test Architect / QA** — verify negative tests for staff self-approval, exact message, zero-item regression, audit payload, tenant-bound URL, metadata-only storage, and no raw-byte persistence.

### Success criteria

- All Story 3.6 ACs pass; exact string `"Every item receipt must have at least one photograph."` is asserted in tests.
- Zero-item credit creation and zero-item settled status remain green (`epics.md:1595-1603,1616-1618`).
- Staff cannot approve, reject, or self-approve a collateral photo exception; owner approval unblocks once and rejection keeps the lock.
- Category 3 audit events are authoritative, append-only, tenant-bound, and include requester, reviewer, item, reason, decision, and timestamp.
- No new permission is added; no raw image bytes are stored in relational tables; signed URLs expire in ≤15 minutes.
- `flutter analyze` is clean and `flutter test test/unit/ test/widget/` is green.
- `sprint-status.yaml` Story 3.6 moves to `done` only through the normal build/review flow; retrospective items 22/33/136 close only with that evidence.

### Explicitly not in scope

- No PRD, architecture, UX, or existing story AC edits.
- No customer-photo Story 2.2/2.3 restoration.
- No schema cleanup or deletion of dormant collateral-photo-exception tables/DAO/review screen.
- No code changes, commits, pushes, or merges are made by this proposal.

---

## 6. Approval Status

Approved by Raheek on 2026-11-26 at 23:53. Checklist complete. Individual edit proposals 1–4 were approved and applied to `epics.md`, `sprint-status.yaml`, `deferred-work.md`, and `remediation-priority-plan-2026-11-26.md`. The sprint-status action item was appended after existing non-retro entries and marked `done` to preserve the remediation plan's ID mapping. Scope classification: **Moderate**. Routed to Product Owner / Developer for Story 3.6 implementation; Test Architect for verification gates. No code was changed by this Correct Course workflow.
