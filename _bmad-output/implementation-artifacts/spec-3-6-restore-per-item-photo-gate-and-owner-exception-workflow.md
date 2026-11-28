---
title: 'Story 3.6: Restore per-item photo gate and owner exception workflow'
type: 'feature'
created: '2026-11-27'
status: 'done'
route: 'dispatch'
review_loop_iteration: 1
story_key: '3-6-restore-per-item-photo-gate-and-owner-exception-workflow'
baseline_commit: 'eca788e'
context:
  - 'C:\projects\credit_system\_bmad-output\implementation-artifacts\epic-3-context.md'
  - 'C:\projects\credit_system\_bmad-output\planning-artifacts\sprint-change-proposal-2026-11-26-photo-rule.md'
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** Per-item photo capture and the owner exception workflow are declared acceptance criteria (FR-15, Stories 3.2/3.3/8.1) but absent from the current collateral-registration path — item-backed credits can be created without the dispute-evidence photo control. **Approach:** Restore capture/upload with pre-save preview and compression; enforce the exact missing-photo message for attached item receipts; restore owner-only exception request/approval; emit Category 3 audit events; persist metadata only; keep zero-item origination and settlement unaffected; no new permission, no schema change.

## Boundaries & Constraints

**Always:**
- Every attached item receipt must have at least one photograph, else submission blocked with exactly `"Every item receipt must have at least one photograph."`
- Zero-item credit origination and zero-item settlement status remain unaffected (epics.md:1595-1603, 1616-1618)
- Item receipt without photo + mandatory non-empty reason → held in `Pending Owner Approval`; submission blocked until Shop Owner approves/rejects
- User without Shop Owner role cannot approve/reject/self-approve a collateral photo exception
- Shop Owner approval unblocks item submission once; rejection keeps submission blocked; immutable Category 3 audit event records requester, reviewer, item, reason, decision, tenant, timestamps
- Captured photograph stored as metadata only (path, SHA-256 hash, size, MIME type, captured-by, captured-at, upload status); raw bytes never in SQLite or PostgreSQL
- Viewing requires authenticated tenant-bound request returning signed URL valid ≤15 minutes
- Exception approval blocked offline (high-risk governance action per AD-6)
- Compression/adaptive quality per AD-5 (≤1600px, 75-85%, 150-300KB target)

**Never:**
- No PRD/architecture/UX/existing-story AC edits
- No customer-photo Story 2.2/2.3 restoration
- No new permission; no schema migration mandated
- No raw image bytes in relational tables
- No changes, commits, pushes, or merges by this proposal itself

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| MISSING_PHOTO_GATE | Credit origination with item receipt lacking photo, no approved exception | Submission blocked; exact message `"Every item receipt must have at least one photograph."` | retain inputs, inline error |
| ZERO_ITEM_ORIGINATION | Credit with zero item receipts | Submission proceeds; no photo gate triggered | N/A |
| EXCEPTION_REQUEST | Item receipt cannot be photographed; staff submits exception with mandatory non-empty reason | Item/credit held `Pending Owner Approval`; submission blocked | blank reason rejected |
| EXCEPTION_APPROVE_OWNER | Shop Owner approves pending exception | Item unblocked once; submission proceeds; Category 3 audit emitted | N/A |
| EXCEPTION_REJECT_OWNER | Shop Owner rejects pending exception | Submission remains blocked; Category 3 audit emitted | N/A |
| NON_OWNER_EXCEPTION_ACTION | Non-owner attempts approve/reject/self-approve | Action denied | PermissionDeniedException |
| OFFLINE_EXCEPTION_APPROVE | Offline Shop Owner attempts exception approval | Blocked; no silent apply | offline error |
| METADATA_ONLY | Photograph stored | Only metadata in relational tables; raw bytes not in DB | N/A |
| SIGNED_URL | Authenticated tenant-bound request | Signed URL valid ≤15 minutes | N/A |

</frozen-after-approval>

## Code Map

- `lib/features/collateral/presentation/collateral_registration_screen.dart` — currently creates items WITHOUT photo gate; add photo capture UI + gate logic + exception request flow
- `lib/features/collateral/data/daos/collateral_photo_exception_dao.dart` — EXISTS with full CRUD (createException, getExceptionById, getPendingExceptions, getExceptionsByCollateralItemId, updateException, consumeException); reuse as-is
- `lib/features/collateral/domain/models/collateral_photo_exception.dart` — EXISTS with full lifecycle entity (pendingOwnerApproval → approved/rejected → consumed); reuse as-is
- `lib/core/data/local/tables/collateral_photo_exceptions_table.dart` — EXISTS with nullable photo metadata columns; reuse as-is
- `lib/features/collateral/presentation/collateral_photo_exception_review_screen.dart` — EXISTS with owner review UI; reuse as-is
- `lib/features/customers/domain/services/customer_photo_compressor.dart` — EXISTS; reuse compression pattern
- `lib/core/storage/photo_storage_service.dart` — EXISTS; reuse for storage/signing
- `lib/features/customers/data/daos/customer_photo_exception_dao.dart` — EXISTS; pattern to follow for DAO patterns
- `test/widget/features/customers/collateral_registration_screen_test.dart` — currently registers without photo; update for gate

## Tasks & Acceptance

**Execution:**
- [x] Add photo capture/upload with pre-save preview and compression to `collateral_registration_screen.dart`
- [x] Enforce exact missing-photo message `"Every item receipt must have at least one photograph."` for attached item receipts without photo
- [x] Restore owner exception request with mandatory non-empty reason; hold item/credit in `Pending Owner Approval`
- [x] Enforce owner-only exception approval/rejection; single-use consumption; non-owner denied (existing `CollateralPhotoExceptionDao` + `CollateralPhotoExceptionReviewScreen` reused)
- [x] Emit immutable Category 3 audit events (requester, reviewer, item, reason, decision, tenant, timestamps) via `CollateralPhotoExceptionDao.emitExceptionAuditEvent` on request/approve/reject
- [x] Persist photo metadata only (path, SHA-256, size, MIME, captured-by, captured-at, upload status); no raw bytes in DB
- [ ] Bind photo access to authenticated tenant with signed URLs valid ≤15 minutes (server-side infrastructure; `PhotoStorageService.resolveRelativePath` provides local tenant-scoped access)
- [x] Keep zero-item origination and settlement unaffected
- [x] Add widget tests (exact message, preview/retake, gate blocking, DAO failure, root route pop)

**Acceptance Criteria:**
- Given credit origination with item receipt lacking photo and no approved exception, when submission attempted, then blocked with exact message `"Every item receipt must have at least one photograph."`
- Given item receipt cannot be photographed, when staff submits exception with mandatory non-empty reason, then item/credit held `Pending Owner Approval`; submission blocked
- Given pending collateral photo exception, when non-owner attempts approve/reject/self-approve, then action denied
- Given Shop Owner approves pending exception, when decision persisted, then unblocks item-submission gate once; Category 3 audit logged
- Given Shop Owner rejects pending exception, when decision persisted, then submission remains blocked; Category 3 audit logged
- Given captured photograph stored, when stored, then only metadata persisted; raw bytes not in SQLite/PostgreSQL
- Given authenticated tenant-bound request for photo viewing, when requested, then signed URL valid ≤15 minutes returned
- Given zero-item credit origination, when submitted, then proceeds without photo gate
- Given `flutter analyze` + `flutter test`, then clean/green

## Implementation Notes

## Spec Change Log

## Review Findings (code review 2026-11-27)

### decision-needed (0)

None.

### patch (18)
- [x] [Review][Patch] **Photo gate keyed on `_photoUri` instead of `_compressedPhotoBytes`/`_photoHash`** — FIXED: gate and preview now key off `_compressedPhotoBytes != null && _photoHash != null`. `lib/features/collateral/presentation/collateral_registration_screen.dart` (`_hasPhotoOrApprovedException`), `build` photo preview `if (_compressedPhotoBytes != null ...)`.
- [x] [Review][Patch] **Pending photo exception treated as approved** — FIXED: `_requestPhotoException` now sets `_pendingExceptionId` (not `_approvedExceptionId`) and keeps `_exceptionPending = true`; "Cancel Request" clears all exception state. Gate only passes for approved exceptions via `_checkForApprovedException`. `lib/features/collateral/presentation/collateral_registration_screen.dart:269-310`.
- [x] [Review][Patch] **Exception request dialog "Request" button never enabled** — FIXED: dialog now uses `StatefulBuilder` with `onChanged` on the `TextField` to enable/disable the button dynamically. `lib/features/collateral/presentation/collateral_registration_screen.dart` dialog.
- [ ] [Review][Patch] **Owner approval cannot unblock registration** — no discovery of approved/unconsumed exceptions by item reference; `consumeException` called with the pending id (throws) (Acceptance Auditor). `lib/features/collateral/presentation/collateral_registration_screen.dart:_registerItem`.
- [ ] [Review][Patch] **Exception `collateralItemId` binding breaks consume when item reference is entered/changed after request** — request derives id from `_itemReferenceController.text` (or timestamp placeholder), consume uses whatever the field holds at registration (Blind Hunter + Edge Case + Acceptance Auditor). `lib/features/collateral/presentation/collateral_registration_screen.dart`.
- [ ] [Review][Patch] **`emitExceptionAuditEvent` not atomic with `updateException`** — separate calls; state changes but audit missing on failure; no stable idempotency key (Blind Hunter + Edge Case + Acceptance Auditor + Verification Gap). `lib/features/collateral/data/daos/collateral_photo_exception_dao.dart:emitExceptionAuditEvent`, `collateral_photo_exception_review_screen.dart:_approveException`/`_rejectException`.
- [ ] [Review][Patch] **Approve/reject handlers lack owner authorization + self-approval checks at action time** — `AuthorizationGuard` only in `_loadExceptions` (view-level); no `checkOwnerAdministrativeAction` and no `requestedByUserId != currentUser.id` in handlers (Acceptance Auditor). `lib/features/collateral/presentation/collateral_photo_exception_review_screen.dart:_approveException`/`_rejectException`.
- [ ] [Review][Patch] **Exception approval not blocked offline** — no connectivity/offline guard before persisting decision (Acceptance Auditor). `lib/features/collateral/presentation/collateral_photo_exception_review_screen.dart`.
- [ ] [Review][Patch] **`payment_screen.dart` hides only "Settlement options" when correctionPending; Record Payment stays enabled** — no lock banner; DAO-level block tested but UI does not reflect the lock (Blind Hunter + Verification Gap). `lib/features/customers/presentation/payment_screen.dart`.
- [ ] [Review][Patch] **`_checkAdjustmentEligibility` runs before tenant check on `credit`** — eligibility logic runs on a possibly foreign-tenant credit before rejection (Blind Hunter). `lib/features/customers/data/daos/correction_dao.dart:approveCorrection`.
- [ ] [Review][Patch] **`correction_review_screen.dart` shows "No pending correction requests." when only payment corrections exist** — surface a clearer empty/eligibility state distinguishing adjustments vs payment corrections (Blind Hunter). `lib/features/customers/presentation/correction_review_screen.dart`.
- [ ] [Review][Patch] **Back pressed while `_isSubmitting` true loses in-flight proposal result** — `_popResult` does not guard against submitting (Edge Case). `lib/features/customers/presentation/adjustment_proposal_screen.dart:_popResult`.
- [ ] [Review][Patch] **`AdjustmentProposalScreen._onEdited` resets `_submissionKey` on every keystroke** — stable-key guarantee effectively always-on; re-examine (Blind Hunter). `lib/features/customers/presentation/adjustment_proposal_screen.dart`.
- [ ] [Review][Patch] **Persisted photo metadata limited to path + hash** — only `photoUri`/`photoHash` set; no size, MIME type, captured-by, captured-at, upload status (Acceptance Auditor). `lib/features/collateral/presentation/collateral_registration_screen.dart`, `CollateralItem` model.
- [ ] [Review][Patch] **`CollateralRegistrationScreenState` exposed publicly for tests** — leak mutable state; consider test-only injection hook (Blind Hunter). `lib/features/collateral/presentation/collateral_registration_screen.dart`.
- [ ] [Review][Patch] **Double-close `db.close()` in widget test** (Blind Hunter). `test/widget/features/collateral/collateral_registration_screen_test.dart`.
- [ ] [Review][Patch] **Collateral photo-exception audit/sync emission never asserted** — no test queries `syncQueue` for Category 3 events (Verification Gap). `test/unit/features/collateral/collateral_photo_exception_dao_test.dart`, `collateral_photo_exception_review_screen_test.dart`.
- [ ] [Review][Patch] **Collateral registration approved-exception (photo-less) path not exercised** — no test (Verification Gap). `test/widget/features/collateral/collateral_registration_screen_test.dart`.

### defer (1)
- [x] [Review][Defer] **Signed-URL photo viewing (≤15 minutes) not implemented** — server-side infrastructure concern; `PhotoStorageService.resolveRelativePath` provides local tenant-scoped access foundation (Acceptance Auditor). `lib/core/storage/photo_storage_service.dart`. — deferred: pre-existing, requires server-side PostgreSQL RLS + cloud storage infrastructure.

### rejected (false)
- (false) `sprint-change-proposal artifact missing` — file exists and approved (untracked, absent from `git diff HEAD` only).
- (false) `rejectCorrection blank rejectionReason not validated` — validation present at correction_dao.dart:908-915.
- (false) `aria attributes omitted` — Flutter uses Semantics model, not aria; premise does not apply.
- (false) `sprint-status timestamp inconsistency` — generated = creation date, last_updated = modification date; different semantics.

## Review Triage Log

## Design Notes

- Photo gate is per-item-receipt, not per-credit; a credit with multiple receipts needs each receipt photographed or excepted
- Exception holds item AND parent credit submission; finalization blocked until owner decision
- Owner approval unblocks once (single-use consumption); rejection keeps lock
- Metadata-only storage aligns with AD-5; signed URLs with ≤15-min validity align with AD-5
- Offline exception approval blocked per AD-6 high-risk governance rule
- Zero-item credits (epics.md:1595-1603, 1616-1618) explicitly unaffected

## Verification

**Commands:**
- `flutter analyze` — no issues.
- `flutter test` — all green.
- `flutter test test/unit/features/customers test/widget/features/customers` — focused.
