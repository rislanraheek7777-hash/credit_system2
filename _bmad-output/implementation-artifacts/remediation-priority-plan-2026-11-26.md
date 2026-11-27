---
title: 'Remediation Priority Plan — 145 Open Retrospective Action Items'
type: 'analysis'
created: '2026-11-26'
source: '_bmad-output/implementation-artifacts/sprint-status.yaml'
status: 'proposed'
---

# Remediation Priority Plan — 2026-11-26

## Purpose

This plan prioritises the **145 open action items** produced by the eight completed epics' retrospectives (Epic 1–8, all verdicts `rejected`). It does **not** change status, close items, assign people, or modify code. All items remain `open` in `sprint-status.yaml`.

**ID convention:** numbers below are the numeric suffix of each item's `id` in `sprint-status.yaml` (for example `63` = `epic-5-retro-item-63-enforce-correctionpending-payment-lock-i`; `1`–`3` are `preexisting-1`–`preexisting-3`). Item `4` is already `done` and excluded.

## Prioritisation rules

1. **Ambiguity first:** decisions that determine whether code should be built or formally descoped must precede implementation.
2. **Security and money integrity before polish:** tenant isolation, authentication, audit integrity, idempotency and financial state transitions are release blockers.
3. **A gate is only as good as its test:** every fix in a security/financial wave requires a negative test and, where applicable, real PostgreSQL/pgTAP evidence.
4. **Green before refactor:** make the full suite pass and CI merge-blocking before large architectural moves.
5. **Reconcile artifacts alongside decisions:** an approved deferral is only valid when planning artifacts and story status agree.

## Summary

| Wave | Theme | Items | Exit criterion |
|---|---|---:|---|
| **W0** | Decisions, descopes and artifact reconciliation | 23 | Every unresolved scope question has an accepted change proposal or a committed implementation decision; planning artifacts and story statuses agree. |
| **W1** | Security, tenant isolation, audit integrity, financial correctness | 68 | Negative tests and real DB evidence prove no cross-tenant leaks, no auth bypass, canonical audit categories, and correct money/custody state transitions. |
| **W2** | Red tests, AC verification and blocking CI | 26 | `flutter test test/unit/ test/widget/` is green; no placeholder assertions; unit/widget, boundary, integration and pgTAP gates block merges. |
| **W3** | Architecture consolidation and god-class decomposition | 14 | Feature boundaries, one audit writer/category catalogue/PDF renderer, and size/layering checks align with the architecture spine. |
| **W4** | Low-risk hardening, UX polish and documentation | 14 | Remaining edge cases, wording, paging, offline indicators and doc drift are resolved without changing behaviour. |

---

## W0 — Decisions, descopes and artifact reconciliation (23 items)

**Do these first.** They unblock W1/W2 by deciding whether a gap is a bug or an accepted scope change.

| Decision cluster | IDs |
|---|---|
| Photo rule and exception workflows — DECIDED 2026-11-26: restore via Story 3.6; customer-photo exceptions remain separate | 22, 33, 136 |
| Target-credit selection, cancellation UI, thermal slip, full-forgiveness disposition and other AC descopes | 23, 48, 59, 60, 61, 82 |
| Already-approved change proposals still recorded as open — ratify and close out the documentation | 1, 2, 3, 75 |
| Spec/artifact reconciliation — stale wording, paths, status labels, supersession, missing spec-6 artifacts, Category wording, BH-5/BH-8 scope limits | 12, 28, 42, 81, 107, 131, 135, 145, 146 |
| Navigation / workflow descope decisions for exception-review and custody-return screens | 40 |

**First decision — resolved 2026-11-26:** the per-item photo rule is restored, not descoped (`sprint-change-proposal-2026-11-26-photo-rule.md`). The rule remains a declared AC in Epic 3 and Epic 8 (`epics.md:825,1614`) and required behaviour in `epic-8-context.md:18,30,43`; implementation is tracked by Story 3.6 and the existing items **22**, **33**, **136** remain open until that story passes review. Customer-photo exception work remains separate.

---

## W1 — Security, tenant isolation, audit integrity and financial correctness (68 items)

**Release blockers.** Each cluster needs negative tests; "positive path works" is not sufficient evidence.

### Authentication, tenant binding and access control

| Cluster | IDs | Required evidence |
|---|---|---|
| JWT secret, auth fail-closed, PlatformAdminGuard, real tenant-context enforcement | 5, 6, 8, 11 | No compile-time JWT fallback; offline refresh cannot reach privileged paths; authoritative DB check; real PostgreSQL `SET LOCAL`/RLS test; 403 for platform-admin boundary bypass. |
| Customer/server masking and owner exemptions | 17, 18, 19, 20, 21, 25 | Server-sourced masking/photo path, actor-only permission derivation, signed-URL expiry ≤15 min with HMAC/tamper tests, no owner cross-tenant exemption, `registerCustomers` enforced. |
| Cross-tenant actor bindings on financial and collateral screens/DAOs | 7, 64, 85, 109, 112, 118, 141, 142 | Forged `shopId` / owner-role / deactivated-actor tests; audit viewer and dashboard/export bound to authenticated tenant; no caller-supplied row maps. |
| Real PostgreSQL security evidence | 29, 43, 57, 72, 103, 122 | Replace placeholder `expect(true, isTrue)` with real RLS/cross-tenant/audit assertions for customers, collateral, credits, payments and overdue; 12-enforcing-permission × Category-14-alert matrix. |

### Audit integrity and PII

| Cluster | IDs | Required evidence |
|---|---|---|
| Canonical audit categories and authoritative writes | 24, 34, 50, 55, 65, 90, 91, 102, 117 | Category 1/2/3/5/8/9/10/11/13 emitted on real paths; Category 8 collision resolved; actor/tenant/shop fields asserted in decoded payloads. |
| PII handling and security alerts | 70, 71, 119, 120 | No raw NIC in audit `customerId`; active-account checks on PII rendering; Category 14 emitted on denied operations; non-secret PII redacted server-side. |
| pgTAP immutability and blocking integration gate | 121, 123 | Exact `002` trigger message, `TRUNCATE` coverage, pgTAP invoked by CI, `DATABASE_URL` supplied via `--dart-define` or equivalent, no `|| true`. |

### Money, idempotency and custody state transitions

| Cluster | IDs | Required evidence |
|---|---|---|
| Credit origination/disbursement correctness | 49, 51, 52, 56 | Shop-scoped idempotent replay; undisbursed payment block with exact message; timezone fail-closed; document snapshot persisted only after successful authorisation. |
| Payment and correction correctness | 63, 73, 74, 76, 77 | `correctionPending` lock enforced in DAO; ledger rows per double-entry formula; UUIDv4 keys and mid-transaction rollback; reason field; integer-minor-unit formatting. |
| Collateral custody integrity | 26, 35, 36, 37, 38, 39, 41 | Active/owner authorisation in approve/reject handlers and DAO; conditional compare-and-set writes; FSM-validated discrepancy; mandatory generated item references and UUIDs; handover confirmation recorded. |
| Overdue and extension correctness | 84, 86, 87, 88, 89, 92, 93, 98, 100, 106 | Local-midnight trigger, timezone fail-closed, no extension on pending disbursement, idempotent replay, customer/credit binding, no multiple resolutions, partial payment cannot clear overdue prematurely, immutability and input bounds. |
| Backup and restore integrity | 125, 126, 128 | Real WAL/PITR evidence with measured RPO/RTO and stored drill output; S3 versioning/SSE/path policy with delete-marker test; encrypted consistent offline backups. |

---

## W2 — Red tests, declared-AC verification and blocking CI (26 items)

These make the current red baseline trustworthy and prevent regressions from returning.

| Cluster | IDs |
|---|---|
| Fix deterministic failures and rebuild the baseline | 66 (`payment_screen_test.dart:167`), 108 (`dashboard_live_metrics_test.dart:134`), 144 (capture all 28 full-suite failures with names/owners) |
| Replace placeholder assertions and add negative security coverage | 9, 16, 32, 47 |
| Exact AC assertions for events, banners and document strings | 58, 67, 69, 99, 101, 137, 138, 139, 140 |
| Dashboard/export/report behaviour and format fidelity | 110, 111, 113, 114, 115, 116, 129, 130 |
| CI gate repair and lint path correction | 10, 124 |

**Required exit state:** `flutter analyze` clean; `flutter test test/unit/ test/widget/` green; CI fails on the boundary test, pgTAP, integration and the full unit/widget glob; every security gate has a negative test; no `expect(true, isTrue)` placeholders remain in boundary/integration suites.

---

## W3 — Architecture consolidation and god-class decomposition (14 items)

Schedule only after W1/W2 behaviour is stable, so refactors preserve proven behaviour.

| Cluster | IDs |
|---|---|
| One authoritative domain/data/presentation boundary per feature | 13, 30, 44, 62, 78, 104, 132 |
| One audit writer, category catalogue and PDF renderer | 45, 80, 133 |
| Decompose oversized DAOs/screens and enforce growth checks | 14, 79, 134 |
| Reuse shared predicates and helpers | 105 |

---

## W4 — Low-risk hardening, UX polish and documentation (14 items)

| Cluster | IDs |
|---|---|
| Edge-case hardening | 15, 27, 31, 46, 53 |
| UX and status visibility | 54, 94, 95, 96, 97, 127 |
| Document/receipt polish | 68, 83 |
| Derived-status ordering observation | 143 |

Every item has exactly one authoritative wave assignment; the four wave totals sum to 145.

---

## Recommended execution order

1. **Decision spike (W0):** resolve photo rule (22/33/136), then the remaining descope/ratification items.
2. **Auth and tenant hardening (W1):** 5, 6, 8, 11, then 18/19/64/85/109/112/118/141/142.
3. **Financial state correctness (W1):** 63, 49, 73, 84, 87, 88, 89, 98.
4. **Evidence and gates (W2/W1):** 10, 123, 9, 29, 43, 57, 72, 103, 122, then 66, 108, 144.
5. **Audit/PII closure (W1):** 7, 24, 34, 65, 70, 71, 90, 91, 117, 119, 120, 121.
6. **Green baseline and AC verification (W2):** remaining W2 items.
7. **Architecture and polish (W3 → W4).**

## Scope note

No action items were closed or relabelled, no owners were assigned to named people, and no code was changed. This plan is an analysis artifact derived solely from the retrospective and sprint-status evidence; the human decides execution.
