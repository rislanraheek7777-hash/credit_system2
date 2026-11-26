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
- Layout: emphasized `_WatermarkBanner` (exact `content.watermark`, `scheme.errorContainer` + `Icons.warning_amber_rounded`, top + bottom); title in `scheme.surface` card (`Icons.description_outlined`); shop `headerLines` card (`Icons.storefront_outlined`); `bodyLines` card (`Icons.receipt_long_outlined`); `footerLines` muted card (`scheme.surfaceContainerLow`, `Icons.info_outline`). Cards Material 3 rounded-16 + `outlineVariant`, spacing 12/16.
- Content contract preserved: exactly the resolved strings printed once each, same order, no re-wording, no duplication, no extra printed text, no dropped lines; `kDraftSignatureLabel` rendered once; watermark + `kDraftWatermark` footer line + `kPreliminaryDueDateDisclosure` + `kDraftCashNotDisbursedDisclosure` rendered as in `CreditDocumentContent`.
- Presentation-only emphasis `_emphasised` bolds `Amount:` / `Current Outstanding Balance:` / `Preliminary Due Date*` / `Origination Date:` / `Agreed Term:` lines; no text change. `kDraftSignatureLabel` footer line styled bold on-surface. Note `kPreliminaryDueDateDisclosure` also starts with `Preliminary Due Date`, so it is bolded too (styling only).
- Material 3 `ColorScheme` tokens only (`scheme.primary`, `error`, `errorContainer`, `onErrorContainer`, `surface`, `surfaceContainerLow`, `outlineVariant`, `onSurface`, `onSurfaceVariant`); works in light + dark themes.
- Verification: `flutter analyze` full project clean; `flutter test` on `credit_details_screen_test`, `customer_profile_screen_test`, `credit_origination_screen_test`, `document_generation_service_test` = 110 passed.
- 2026-11-26 (oneshot review resume): Added missing bottom draft-watermark banner to match spec (“top + bottom”) and ensure mandatory watermark is prominent. Updated `credit_draft_agreement_view_screen_test.dart` expectations for two banner instances + footer line (3 total watermark occurrences). `flutter test test/widget/features/customers/credit_draft_agreement_view_screen_test.dart` = 3 passed.

## Review Triage Log

- `low` (patched): Mandatory watermark de-emphasized in footer card — real visual inconsistency; footer watermark line remains present but bottom banner was missing in current implementation. Patched by restoring bottom watermark banner; mandatory watermark remains prominent at top and bottom and exact string preserved.
- `low` (no patch needed / already handled in current implementation): Preliminary due-date disclosure styled inconsistently — footer emphasis logic already applies `_emphasised()` in current screen; no text change required.
- `low` (patched): Empty content sections still render empty cards — added defensive guards to skip header/body/footer cards when their line lists are empty, preserving the content contract for non-empty content.
- `medium` (patched): No layout-level widget coverage for content-preservation contract — added/updated `credit_draft_agreement_view_screen_test.dart` to assert exact resolved strings, watermark/banner counts, disclosures, and emphasis without re-wording.
- `low` (rejected): Body/header line text relies on inherited color — current implementation uses theme `bodyMedium`/`bodySmall` with M3 scheme-aware card surfaces; no demonstrated contrast/contract issue, and fix would be minor styling churn.
