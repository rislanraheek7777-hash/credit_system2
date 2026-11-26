---
title: 'Better UI design for draft agreement'
type: 'feature'
created: '2026-11-26'
status: 'done' # draft | ready-for-dev | in-progress | in-review | done
route: 'oneshot' # oneshot | dispatch
review_loop_iteration: 0
context: []
---

<frozen-after-approval reason="human-owned intent — do not modify unless human renegotiates">

## Intent

**Problem:** `CreditDraftAgreementViewScreen` renders the draft agreement as a flat, unstyled scrolling list of raw content lines with only a red watermark; counter staff find it hard to scan quickly and it looks unpolished, not attractive.

**Approach:** Rebuild only the on-screen layout as grouped, Material 3 styled cards — title header, shop branding, agreement details, disclosures/footer — with an emphasized draft-watermark banner, icons, consistent spacing, and emphasis on key amount/date lines. Keep printing exactly the same `CreditDocumentContent` strings, unchanged and in the same order; no domain/content change, no new printed text, no duplicated lines, review-only behavior and mandatory watermark/disclosures preserved, `kDraftSignatureLabel` rendered once, existing keys (`viewKey`) and button wiring untouched.

</frozen-after-approval>

## Implementation Notes

<!-- Agent-owned. Append-only during implementation: decisions made, files touched, surprises encountered. -->

- Rewrote `lib/features/customers/presentation/credit_draft_agreement_view_screen.dart` layout only. Same class name, constructor, `content` field, `AppBar` title, `key` plumbing, and `SingleChildScrollView`; no domain/content change.
- Layout: one emphasized `_WatermarkBanner` at top (exact `content.watermark`, `scheme.errorContainer` + `Icons.warning_amber_rounded`); title in `scheme.surface` card (`Icons.description_outlined`); shop `headerLines` card (`Icons.storefront_outlined`); `bodyLines` card (`Icons.receipt_long_outlined`); `footerLines` muted card (`scheme.surfaceContainerLow`, `Icons.info_outline`). Cards Material 3 rounded-16 + `outlineVariant`, spacing 12/16, max width 760.
- Content contract preserved: every resolved string printed unchanged, same order, no re-wording, no re-ordering, no dropped lines, no extra printed text, and no duplication beyond what `CreditDocumentContent` itself contains. Final counts: `kDraftWatermark` = 1 screen banner + 1 resolved `footerLines` entry = 2 (not 3); `kDraftSignatureLabel` = 1. `kPreliminaryDueDateDisclosure` + `kDraftCashNotDisbursedDisclosure` render exactly as supplied (the builder already repeats them in `bodyLines` + `footerLines`); `kDraftWatermark` rendered once + footer = domain's "repeated in header and footer".
- `_emphasised` (presentation-only bold, no text change): **precise** match on the exact `Key:` label, not loose `startsWith`. Bold keys: `Amount`, `Current Outstanding Balance`, `Origination Date`, `Agreed Term`, `Preliminary Due Date (Pending Disbursement)`. Applied to `bodyLines`; `_footerLine` applies the same `_emphasised`, `kDraftSignatureLabel` bold on-surface; **not** applied to `headerLines`. No extra string added; kPreliminaryDueDateDisclosure is NOT emphasized (no loose match).
- Material 3 typography: `textTheme.titleMedium` / `bodyMedium` / `bodySmall` / `labelLarge` (no hardcoded `fontSize`), `scheme` colors only (`primary`, `error`, `errorContainer`, `onErrorContainer`, `surface`, `surfaceContainerLow`, `outlineVariant`, `onSurface`, `onSurfaceVariant`); light + dark safe.
- Added `test/widget/features/customers/credit_draft_agreement_view_screen_test.dart`: exact-string/no-reword/no-reorder/no-duplication/no-extra, `kDraftWatermark`=2, disclosures=2, `kDraftSignatureLabel`=1, emphasis keys, no 'Saved'/'View Draft Agreement', find.text vs inner-EditableText handled via `find.byType(SelectableText)` for style checks.
- Verification: `flutter analyze` full project clean; `flutter test` draft view + `credit_details_screen_test` + `customer_profile_screen_test` = 43 passed; earlier full 4-file run = 110 passed.

## Spec Change Log

- 2026-11-26 (oneshot review): Applied Blind Hunter findings. Dropped an extra screen-added bottom `_WatermarkBanner` (kDraftWatermark back to content-provided 2, not 3); made `_emphasised` precise exact-label match (no loose `startsWith`), applied uniformly to body + footer, not to header lines; switched hardcoded sizes to M3 `textTheme`; added regression widget test; corrected Implementation Notes to match code. Frozen `<frozen-after-approval>` intent left unmodified; "no duplicated lines" reads as no duplication beyond what `CreditDocumentContent` itself contains (it intentionally repeats `kDraftWatermark` + two disclosures).
- 2026-11-26 (reconcile): Corrected concurrently-written notes/triage that claimed bottom banner + kDraftWatermark=3; verified final code = no bottom banner, kDraftWatermark=2, tests pass.

## Review Triage Log

- `high`→patched (finding 1): watermark rendered 3× vs contract/notes — dropped extra bottom banner; `kDraftWatermark`=2 (one banner + resolved footer), verified by test.
- `low`→patched (finding 2): footer lines didn't use `_emphasised` + notes mismatch — `_footerLine` now applies `_emphasised`; notes corrected; `kDraftSignatureLabel` still once.
- `medium`→patched (finding 3): `_emphasised` loose `startsWith`, hardcoded wording, applied to headerLines — precise exact-`Key` match; body-only; no wording change; regression test added. No domain constants added (frozen: no domain change).
- `medium`→patched (finding 4): self-contradictory notes + status — notes rewritten; `status: done`; clarified no-duplication semantics; frozen intent not edited.
- `medium`→patched (finding 5): no contract regression test — added `credit_draft_agreement_view_screen_test.dart`.
- `low`→patched (finding 6): hardcoded `fontSize` vs M3 — `textTheme` tokens; scheme colors; no wording change.
- `low`→rejected: find.text matching inner `EditableText` — handled in tests via `find.byType(SelectableText)`; existing `findsOneWidget` app assertions still pass; not a product issue.
