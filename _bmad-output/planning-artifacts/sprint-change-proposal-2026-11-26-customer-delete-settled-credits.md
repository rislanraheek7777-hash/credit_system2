---
title: 'Sprint Change Proposal — Customer soft delete with settled credits'
date: '2026-11-26'
status: 'approved'
trigger: 'Allow soft delete from the customer profile when all of a customer''s credits are settled'
mode: 'Batch (tight scope per human instruction: "just enable delete button if all credits are settled")'
output_file_note: 'Default path sprint-change-proposal-2026-11-26.md already exists (different change); this proposal uses a suffixed filename to avoid overwriting it.'
---

# Sprint Change Proposal — Customer soft delete with settled credits

## 1. Issue Summary

**Problem.** The customer profile's **Delete customer** action is currently eligible only when the customer has **zero credit rows**. The human has requested that a customer whose credit rows are **all `settled`** also be eligible for soft delete.

**Context of discovery.** Raised on 2026-11-26 during post-implementation use of the customer profile. This renegotiates a human-approved decision recorded in `spec-customer-soft-delete-no-credits.md` (2026-11-19), which explicitly froze eligibility at "zero credits ever, of any status".

**Agreed new rule.** A customer is delete-eligible when **no credit row has a status other than `settled`**. Zero credits still qualifies. Any `active`, `overdue`, `cancelled`, or pending-disbursement credit still blocks deletion.

**Evidence.**

| Surface | Current behavior | Location |
|---|---|---|
| Frozen spec — Always | "Any credit row blocks deletion" | `spec-customer-soft-delete-no-credits.md:24` |
| Frozen spec — Decision 1 | "Zero credits ever, of any status" | `spec-customer-soft-delete-no-credits.md:50` |
| Frozen spec — AC | "at least one credit row of any status ... deletion is not possible" | `spec-customer-soft-delete-no-credits.md:84` |
| UI | `deleteBlockedByCredits = _credits.isNotEmpty` | `lib/features/customers/presentation/customer_profile_screen.dart:623` |
| DAO re-check | Any credit row throws `StateError` | `lib/features/customers/data/daos/customer_dao.dart:242-254` |
| DAO test | Settled credit is used as the blocking fixture | `test/unit/features/customers/customer_dao_test.dart:639-654` |
| Widget test | Active credit asserts disabled button + blocking message | `test/widget/features/customers/customer_profile_screen_test.dart:1350-1375` |

---

## 2. Impact Analysis

### 2.1 Epic Impact

No epic impact. The PRD and `epics.md` contain no customer-delete requirement (verified by searching for soft delete / delete customer / `deleted_at` / zero credit / financial history — no matches). The soft-delete feature was delivered as a dispatch spec outside the numbered epic/story breakdown.

- Epic 2 (Customer identity & onboarding) remains `done`; no story is added, removed, or reopened.
- No epic scope, order, or priority change.

### 2.2 Story / Spec Impact

- `spec-customer-soft-delete-no-credits.md` (status `done`, frozen after approval) must be renegotiated: Intent, Boundaries, I/O matrix, Decision 1, Acceptance Criteria, and Spec Change Log.
- No other implementation spec is affected. Story 5.6 / settle-flow specs are unrelated.

### 2.3 Artifact Conflicts

| Artifact | Conflict | Action |
|---|---|---|
| PRD | None — no delete requirement exists | No change |
| Epics | None | No change |
| Architecture spine | None — no `deleted_at` / customer-removal design recorded | No change |
| UX DESIGN.md / EXPERIENCE.md | None — no delete flow documented | No change |
| `AGENTS.md` | None — no delete rule recorded | No change |
| `sprint-status.yaml` | Missing a record of this decision | Add one open action item under epic 2 |

### 2.4 Technical Impact

- **Schema:** none. `customers.deleted_at`, v27 migration, and all table constraints stay as-is.
- **Permissions:** none. Owner + active gate (`AuthorizationGuard.checkOwnerAdministrativeAction`) and the 14-permission catalog are unchanged.
- **Audit / sync:** none. The same category-1 `customer_soft_deleted` event and `pending_server_ack` queue entry are written.
- **Data safety:** credits, collateral, photos, and audit rows are still untouched by the soft delete. The only behavioral change is which customers pass the eligibility check.
- **Consistency requirement:** the UI gate and the DAO re-check must both use the same rule, otherwise the button could enable while the DAO rejects (or vice versa).

---

## 3. Recommended Approach

**Selected: Option 1 — Direct Adjustment.** Apply a small, localized amendment to the frozen soft-delete spec plus the UI, DAO, and tests. No rollback, no PRD/MVP review.

**Rationale.**

- The change is one eligibility predicate in two places and its tests; schema, permissions, audit, and sync paths are unaffected.
- Reverting the completed soft-delete feature would remove working functionality without simplifying the rule.
- The PRD MVP is unaffected because customer deletion is not a PRD requirement.

**Effort:** Low. **Risk:** Low-to-medium — the only real risk is UI/DAO divergence on the new rule, addressed by paired tests. **Timeline:** no reordering; can be implemented immediately after approval.

**Alternatives considered.**

- Option 2 (rollback): not viable — would delete a working feature to solve a one-line eligibility change.
- Option 3 (MVP review): not viable — nothing in the MVP needs reducing or redefining.

---

## 4. Detailed Change Proposals

### 4.1 Implementation spec — `spec-customer-soft-delete-no-credits.md`

**CC-1 — Intent / Approach (line 18)**

OLD
```
**Approach:** Add a shop-owner-gated "Delete customer" action to the customer profile screen, eligible only when the customer has zero credit records. Deletion is a soft delete (`customers.deleted_at` timestamp), not a hard `DELETE`:
```
NEW
```
**Approach:** Add a shop-owner-gated "Delete customer" action to the customer profile screen, eligible only when the customer has zero credit records or every credit record has status `settled`. Deletion is a soft delete (`customers.deleted_at` timestamp), not a hard `DELETE`:
```
*Rationale:* records the renegotiated eligibility at the top of the frozen block.

**CC-2 — Boundaries / Always (line 24)**

OLD
```
- Eligibility check must consider ALL credit rows for the customer regardless of status (active, overdue, settled, cancelled, pending-disbursement workflow). Any credit row blocks deletion.
```
NEW
```
- Eligibility check must consider ALL credit rows for the customer regardless of status. A credit row blocks deletion unless its status is `settled`; a customer with no credits or only settled credits is eligible.
```
*Rationale:* settled credits no longer create a financial footprint that blocks deletion.

**CC-3 — I/O & Edge-Case Matrix (lines 41-42)**

OLD
```
| Happy path | Owner views customer with zero credits | "Delete customer" button visible; confirm dialog → soft delete succeeds; audit event recorded; navigates back; customer absent from search | N/A |
| Customer has credits | Any credit row exists (any status) | Delete button disabled or shows blocking explanation; no deletion path reachable | Blocking snackbar/dialog naming the restriction |
```
NEW
```
| Happy path | Owner views customer with zero credits, or with credits whose status is all `settled` | "Delete customer" button visible; confirm dialog → soft delete succeeds; audit event recorded; navigates back; customer absent from search | N/A |
| Customer has unsettled credits | Any credit row whose status is not `settled` (active, overdue, cancelled, pending-disbursement) | Delete button disabled or shows blocking explanation; no deletion path reachable | Blocking snackbar/dialog naming the unsettled-credit restriction |
```
*Rationale:* matrix now distinguishes settled-only from genuinely unsettled history.

**CC-4 — Decisions (line 50)**

OLD
```
1. **Eligibility — A:** Zero credits ever, of any status. Only customers with no financial footprint can be soft-deleted.
```
NEW
```
1. **Eligibility — B (2026-11-26):** No non-settled credit rows. Zero credits or only `settled` credits are eligible; any active, overdue, cancelled, or pending-disbursement credit blocks deletion.
```
*Rationale:* explicit human renegotiation of Decision A; keeps the decision log auditable rather than silently editing history.

**CC-5 — Acceptance Criteria (lines 83-84)**

OLD
```
- Given a shop owner viewing a customer with zero credit rows of any status, when they tap "Delete customer" and confirm, then the customer row is soft-deleted (`deleted_at` set), an audit event (category 1) is recorded, and the customer no longer appears in search.
- Given a customer with at least one credit row of any status, when any user opens the profile, then deletion is not possible.
```
NEW
```
- Given a shop owner viewing a customer with zero credit rows, or with credit rows whose status is all `settled`, when they tap "Delete customer" and confirm, then the customer row is soft-deleted (`deleted_at` set), an audit event (category 1) is recorded, and the customer no longer appears in search.
- Given a customer with at least one credit row whose status is not `settled`, when any user opens the profile, then deletion is not possible.
```
*Rationale:* acceptance criteria match the new rule and remain testable.

**CC-6 — Spec Change Log**

Append to the `Spec Change Log` table:
```
| 2026-11-26 | Human decision: customers whose credit rows are all `settled` are eligible for soft delete. Overrides the 2026-11-19 "zero credits ever, any status" eligibility decision; owner gate, soft-delete mechanics, audit, and schema are unchanged. |
```
*Rationale:* frozen-spec changes require a dated log entry.

### 4.2 UI — `lib/features/customers/presentation/customer_profile_screen.dart`

**CC-7 — Eligibility predicate, comments, and blocking message**

OLD (line 623)
```
    final deleteBlockedByCredits = _credits.isNotEmpty;
```
NEW
```
    final deleteBlockedByCredits =
        _credits.any((credit) => credit.status != CreditStatus.settled);
```
OLD (lines 689-690)
```
                      // Disabled while the customer has credit history: any
                      // credit row, in any status, blocks deletion.
```
NEW
```
                      // Disabled while the customer has unsettled credit
                      // history: only settled credits (or none) allow delete.
```
OLD (line 706)
```
                  'Cannot delete: this customer has credit history.',
```
NEW
```
                  'Cannot delete: this customer has unsettled credits.',
```
*Rationale:* enables the button for settled-only customers while keeping the block and an accurate explanation for unsettled credits. `CreditStatus` is already imported (line 14).

### 4.3 DAO re-check — `lib/features/customers/data/daos/customer_dao.dart`

**CC-8 — Import, doc comment, and eligibility query**

Add import (after line 9):
```
import '../../domain/models/credit.dart';
```
OLD (lines 198-200)
```
  /// Eligibility is re-checked here as well: any credit row for the customer,
  /// in any status (including pending-disbursement workflow agreements),
  /// blocks the deletion.
```
NEW
```
  /// Eligibility is re-checked here as well: a credit row blocks deletion
  /// unless its status is `settled` (zero credits also qualifies).
```
OLD (line 206, phrase)
```
  /// already deleted, or has at least one credit row.
```
NEW
```
  /// already deleted, or has at least one non-settled credit row.
```
OLD (lines 242-254)
```
      final creditQuery = select(db.credits)
        ..where((credit) =>
            credit.shopId.equals(shopId) &
            credit.customerId.equals(customerId));
      creditQuery.limit(1);
      final creditRows = await creditQuery.get();
      if (creditRows.isNotEmpty) {
        throw StateError(
          'Cannot delete customer: customer ID "$customerId" has at least one '
          'credit agreement (any status). Customers with financial history '
          'must be retained.',
        );
      }
```
NEW
```
      final creditRows = await (select(db.credits)
            ..where((credit) =>
                credit.shopId.equals(shopId) &
                credit.customerId.equals(customerId)))
          .get();
      if (creditRows.any(
          (credit) => credit.status != CreditStatus.settled.value)) {
        throw StateError(
          'Cannot delete customer: customer ID "$customerId" has at least one '
          'unsettled credit agreement. Only customers with no credits or all '
          'settled credits may be deleted.',
        );
      }
```
*Rationale:* DAO stays the server-of-truth-style backstop and now matches the UI rule. Dart-side comparison avoids depending on a Drift negation helper; credit counts per customer are small.

### 4.4 Tests

**CC-9 — DAO unit test — `test/unit/features/customers/customer_dao_test.dart`**

OLD (test at lines 639-654)
```
    test('a credit row of a non-active status blocks deletion', () async {
      final id = await seedCustomer();
      await insertSettledCredit(id);

      await expectLater(
        () => customerDao.softDeleteCustomer(
          actor: alphaOwner(),
          shopId: shopAlphaId,
          customerId: id,
        ),
        throwsA(isA<StateError>()),
      );

      expect(await readDeletedAt(id), isNull);
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });
```
NEW
```
    test('a settled credit allows deletion', () async {
      final id = await seedCustomer();
      await insertSettledCredit(id);

      await customerDao.softDeleteCustomer(
        actor: alphaOwner(),
        shopId: shopAlphaId,
        customerId: id,
      );

      expect(await readDeletedAt(id), isNotNull);
      expect(await db.select(db.syncQueue).get(), hasLength(1));
    });

    test('a non-settled credit blocks deletion', () async {
      final id = await seedCustomer();
      await insertCreditWithStatus(id, 'active');

      await expectLater(
        () => customerDao.softDeleteCustomer(
          actor: alphaOwner(),
          shopId: shopAlphaId,
          customerId: id,
        ),
        throwsA(isA<StateError>()),
      );

      expect(await readDeletedAt(id), isNull);
      expect(await db.select(db.syncQueue).get(), isEmpty);
    });
```
*Rationale:* pins the new allow case and keeps a blocking case. Add status fixtures for `overdue`, `cancelled`, and pending-disbursement if full matrix coverage is desired.

**CC-10 — Widget test — `test/widget/features/customers/customer_profile_screen_test.dart`**

Keep `seedCredit(db)` (active credit) as the blocking fixture. Add alongside the existing zero-credit test:
```
    testWidgets('owner sees an enabled Delete customer action when all '
        'credits are settled', (WidgetTester tester) async {
      final db = await openTestDatabase();
      await seedShopAndCustomer(db, shopId: shopId, customerId: customerId);
      await insertCredit(
        db,
        Credit(
          id: 'credit-delete-settled-1',
          shopId: shopId,
          customerId: customerId,
          principalCents: 250000,
          balanceCents: 0,
          status: CreditStatus.settled,
          dueDate: DateTime.now().toUtc().add(const Duration(days: 30)),
          createdAt: DateTime.now().toUtc(),
        ),
      );

      await tester.pumpWidget(
        profileScreen(
          db: db,
          shopId: shopId,
          customerId: customerId,
          role: AppRole.shopOwner,
        ),
      );
      await tester.pumpAndSettle();

      expect(deleteButton(tester).onPressed, isNotNull);
      expect(
        find.byKey(const Key('delete_customer_blocked_message')),
        findsNothing,
      );

      await db.close();
    });
```
Update the existing active-credit test's expected message (line 1373):
```
OLD: find.text('Cannot delete: this customer has credit history.')
NEW: find.text('Cannot delete: this customer has unsettled credits.')
```
*Rationale:* proves the new enable path at the UI layer and keeps the old block path accurate.

### 4.5 Sprint tracking — `_bmad-output/implementation-artifacts/sprint-status.yaml`

**CC-11 — Add action item**

Append to `action_items`:
```
  - epic: 2
    action: "Correct Course 2026-11-26: customer soft delete enabled when all credit rows are settled (zero credits still qualifies; any non-settled credit blocks) — see sprint-change-proposal-2026-11-26-customer-delete-settled-credits.md"
    owner: "Developer"
    status: open
```
*Rationale:* keeps the sprint status aligned with the renegotiated decision.

---

## 5. Implementation Handoff

**Scope: Minor.** No schema migration, no permission change, no PRD/epic restructure.

| Recipient | Responsibility |
|---|---|
| Developer (`bmad-build`) | Apply CC-7 … CC-10 in code and tests; run `flutter analyze` and the customer DAO + profile widget suites. |
| Developer / PO (same run) | Apply CC-1 … CC-6 and CC-11 as document edits so the frozen spec and sprint status agree with the code. |
| Code Review (`bmad-code-review`) | Optional extra check of UI/DAO consistency and test coverage after implementation. |

**Sequencing:** approve this proposal → amend spec → implement UI + DAO + tests → verify → commit together.

**Success criteria.**
1. Owner sees an enabled **Delete customer** button for customers with zero credits or all-settled credits.
2. Any non-settled credit still disables the button and shows the updated blocking message.
3. `CustomerDao.softDeleteCustomer` accepts all-settled customers and rejects non-settled ones with `StateError`.
4. Soft delete still writes exactly one category-1 `customer_soft_deleted` audit/sync entry; credits, collateral, photos, and audit rows are untouched.
5. `flutter analyze` clean; customer DAO and customer profile widget tests green.
6. Frozen spec and `sprint-status.yaml` no longer claim "any credit row blocks deletion".

**Explicit non-goals.** No hard delete; no restore/undelete; no changes to credit statuses, collateral custody, payment flows, schema, permissions, or the 14-event audit catalog.

---

## 6. Workflow Execution Log

- Activation: `resolve_customization.py` could not spawn (Windows shell access denied); defaults resolved manually from `customize.toml`; no team/user overrides exist. Prep/append steps and persistent facts are empty.
- Config: `Raheek`, English, intermediate skill level; planning artifacts at `_bmad-output/planning-artifacts`.
- Checklist: Sections 1-4 completed; no PRD/epic/architecture/UX conflict; trigger and new rule confirmed by the human.
- Mode: Batch (human chose "just enable delete button if all credits are settled"; proposals kept minimal and scoped to that rule).
- Proposal file: suffixed filename used because `sprint-change-proposal-2026-11-26.md` already exists for the earlier ungating change.
- Approval: approved as written by Raheek on 2026-11-26; scope classified Minor; handoff routed to Developer (`bmad-build`), with optional `bmad-code-review` afterward.

## Approval

- [x] Approved as written
- [ ] Approved with edits (list below)
- [ ] Rejected

Approved by: Raheek  Date: 2026-11-26

## Application Log

Approved 2026-11-26 by Raheek. Scope: Minor. Routed to Developer (`bmad-build`) for implementation; not yet applied at approval time.
