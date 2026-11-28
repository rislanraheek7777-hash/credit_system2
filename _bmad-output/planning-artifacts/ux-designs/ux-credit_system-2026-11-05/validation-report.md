# Validation Report — Credit System

- **DESIGN.md:** `C:\projects\credit_system\_bmad-output\planning-artifacts\ux-designs\ux-credit_system-2026-11-05\DESIGN.md`
- **EXPERIENCE.md:** `C:\projects\credit_system\_bmad-output\planning-artifacts\ux-designs\ux-credit_system-2026-11-05\EXPERIENCE.md`
- **Run at:** 2026-11-27T00:00:00Z

## Overall verdict

The spine pair is mechanically strong: canonical section order, complete token frontmatter, resolving `{path.to.token}` references, linked mocks, full required EXPERIENCE sections, and broad **Propose adjustment** coverage. Money safety is strong on integer minor units, no floating point, LKR scale-2, positive amount, no negative resulting balance, amount <= balance for reduce, no-op rejection, derived delta, live informational preview, no optimistic balance, correction-pending lock, mandatory audit reason, immutable append-only audit, idempotent submit, and server-error retention.

However, the pair is not yet a fully committed downstream contract. The main blocker is unresolved **Propose adjustment approval semantics**: the redesigned spine says **pending any-user approval** / `pending_approval` / no balance change until approval; the shipped `adjustment_proposal_screen.dart` applies immediately; PRD FR-22 + Story 5.6 require **pending + Shop Owner approval + no self-approval**; other sources say any active user may approve/reject pending corrections; permission counts drift. Resolve with `bmad-correct-course` before `bmad-build`.

Secondary issues: component/status/glossary drift, incomplete state coverage, duplicated Propose adjustment material, token/prose conflicts, insufficient key-flow structure for Flow 5b, accessibility gaps in the static mock, unstable idempotency key lifecycle, explicit server-side re-validation/atomicity not fully pinned, mandatory-reason hygiene, LKR formatting inconsistency, strict `Money.parse` rules not fully spelled out, offline sensitive-action handling, and static-mock limits.

## Category verdicts
- Flow coverage — adequate
- Token completeness — adequate
- Component coverage — thin
- State coverage — thin
- Visual reference coverage — adequate
- Bloat & overspecification — adequate
- Inheritance discipline — thin
- Shape fit — strong

## Findings by severity

Raw counts across reviewer files; overlapping findings are not de-duplicated.

### Critical (2)
- **[Inheritance discipline / Money safety]** Propose-adjustment approval semantics conflict. Spine says `pending_approval` + any active user may approve/reject; shipped applies immediately; PRD FR-22 + Story 5.6 say pending + Shop Owner approval + no self-approval; `AGENTS.md` says any active user may approve/reject; permission counts differ. *Fix:* `bmad-correct-course`; commit one model; align PRD FR-22, Story 5.6, EXPERIENCE, DESIGN, mock, `AGENTS.md`, shipped code; pin propose/approve permissions, self-approval, approval surface, rejection/re-propose, lock timing, submit/pending labels. (`review-rubric.md`, `review-accessibility.md`, `review-counter-speed.md`, `review-money-safety.md`)
- **[Accessibility]** Direction radio cards are not keyboard focusable. `<div role="radio">` without native input/name/radiogroup/tabindex/key handling blocks core task. *Fix:* native `<input type="radio">` in `<fieldset><legend>`, styled as cards, arrow keys, focus. (`review-accessibility.md` A11Y-01)

### High (14)
- **[Flow coverage]** Flow 5b is not numbered, no named protagonist, no climax, no failure path. *Fix:* numbered Kasun flow + approve/reject + offline/server-error failure. (`review-rubric.md` §1)
- **[Inheritance discipline]** Permission model inconsistent: 14 toggles; 12+2 vs 13+3; `recordPayments` / `requestCorrections` / `approveCorrections`; owner-only vs any-user; proposing vs approving. *Fix:* one canonical catalog + exact permission names + one enforcing count. (`review-rubric.md` §7; `review-accessibility.md` A11Y-10; `review-money-safety.md` F1)
- **[Inheritance discipline]** Glossary/status names not identical: `adjustment_credit` / `adjustment_debit` vs `credit` / `debit`; `Reduce balance` vs `Settle the balance`; `Active` vs `ACTIVE`; `Pending approval` vs `pending_approval` vs `Correction Pending Approval`; `Correction-pending lock` variants; `Settle in full` vs `Settle the balance`; `Request Balance Adjustment` vs `Propose adjustment`; `Exception-Held` vs `Exception / Held`. *Fix:* canonical token per term; PRD glossary wins; separate financial vs overall status. (`review-rubric.md` §7; `review-counter-speed.md`; `review-money-safety.md` F7)
- **[Accessibility]** Enter-to-submit not implemented in mock. No `<form>`, submit type=button, no Enter handler. *Fix:* native form + `type="submit"` + define textarea behavior. (`review-accessibility.md` A11Y-02)
- **[Accessibility]** Esc/back not accessible. Back is literal text; no Escape; no focus restoration; no accessible name; no dirty handling. *Fix:* button/link + Escape + restore focus + `aria-label="Back"`. (`review-accessibility.md` A11Y-03)
- **[Accessibility]** No visible focus style; focus can be clipped. *Fix:* `:focus-visible` 3px outline + offset; no outline removal; remove `overflow:hidden` clipping; scroll-padding. (`review-accessibility.md` A11Y-04)
- **[Accessibility]** Inline errors not associated/announced. No `aria-invalid`, `aria-describedby`, `aria-errormessage`, `role=alert` / `aria-live`, focus-first-invalid, native `required`, concrete labels. *Fix:* accessible error pattern + specific rule + current value + retain inputs. (`review-accessibility.md` A11Y-05)
- **[Counter-speed]** Canonical adjustment type labels conflict. *Fix:* section **Adjustment type** → **Reduce balance** (`adjustment_credit`) / **Increase balance** (`adjustment_debit`); reserve **Settle in full** for payment; default reduce for forgiveness. (`review-counter-speed.md` H1; `review-money-safety.md` F7)
- **[Counter-speed]** Only button sticky; current balance/preview scrolls away. *Fix:* pinned current→after strip + scroll padding. (`review-counter-speed.md` H2)
- **[Counter-speed]** Validation/blocked states not rendered in mock. *Fix:* invalid + blocked examples; text + icon; specific rule + value; which field invalid. (`review-counter-speed.md` H3; `review-accessibility.md` A11Y-08)
- **[Counter-speed]** Error recovery not operationalized. *Fix:* inline + summary + `role=alert`, focus, retain, explicit retry, re-enable, no silent clear/success. (`review-counter-speed.md` H4)
- **[Counter-speed]** Fewer clicks conflicts with mandatory second-actor approval; approval UI/self-approval undefined. *Fix:* resolve scope + define approval surface + allow/disallow self-approval + reduce taps. (`review-counter-speed.md` H5)
- **[Counter-speed]** Sticky action incomplete. *Fix:* safe-area, keyboard, blocked-inside, disabled, **Submitting…**, spinner, don't cover last field. (`review-counter-speed.md` H6; `review-accessibility.md` A11Y-14)
- **[Counter-speed]** Audit wording incomplete. *Fix:* concise pre-submit consequence + pending + success + approval/rejection audit + canonical label + match visible/ARIA label. (`review-counter-speed.md` H7; `review-money-safety.md` F4)

### Medium (33)
- **[Component coverage]** Component-name drift (`Receipt` / `Receipts`, `status pill` / `badge-status`, `Correction pending` variants, `Settle in full` undefined). (`review-rubric.md` §3/§7)
- **[Component coverage]** EXPERIENCE-only components lacking DESIGN visual rows; Material-3-inherited marker missing. (`review-rubric.md` §3)
- **[Component coverage]** Canonical tokens not named in EXPERIENCE. (`review-rubric.md` §3)
- **[State coverage]** Per-surface states not enumerated; only Propose adjustment + Credit Details exhaustive. (`review-rubric.md` §4)
- **[State coverage]** Offline/sensitive-action handling vague; queued vs blocked; no silent success. (`review-rubric.md` §4; `review-accessibility.md` A11Y-09; `review-money-safety.md` F9)
- **[Token completeness]** Card padding conflict 24px vs `spacing.5` 20px vs `adjustment-summary` `spacing.4` 16px. (`review-rubric.md` §2)
- **[Token completeness]** App bar flat vs gradient conflict. (`review-rubric.md` §2)
- **[Token completeness]** Balance hero size un-tokenized; mock 24px vs 32/40px. (`review-rubric.md` §2)
- **[Token completeness]** Contrast targets missing; warning/info/border-strong pairs may fail. (`review-rubric.md` §2; `review-accessibility.md` A11Y-15)
- **[Token completeness]** Dark-mode pairs incomplete. (`review-rubric.md` §2)
- **[Bloat]** Propose adjustment duplicated ~5x; keep one authoritative block. (`review-rubric.md` §6)
- **[Accessibility]** Segmented control incorrect tab semantics. *Fix:* `role=group` + `aria-pressed` or full tabs. (`review-accessibility.md` A11Y-06)
- **[Accessibility]** Live preview not announced. *Fix:* stable labels + polite atomic updates + no keystroke spam + no optimistic balance. (`review-accessibility.md` A11Y-07)
- **[Accessibility]** Blocked state not wired to submit. *Fix:* `aria-disabled`, `aria-describedby`, text + icon, announce. (`review-accessibility.md` A11Y-08)
- **[Accessibility]** Permission state unclear/inconsistent; hidden vs disabled not defined. (`review-accessibility.md` A11Y-10)
- **[Accessibility]** Submitting/server-error/pending not announced. *Fix:* `aria-busy`, live regions, no duplicate, retain, no optimistic. (`review-accessibility.md` A11Y-11)
- **[Accessibility]** Touch targets/spacing not guaranteed. *Fix:* native targets >=44px + >=8px gap + dynamic type. (`review-accessibility.md` A11Y-12)
- **[Accessibility]** Dynamic type/no truncation not implemented. *Fix:* rem, wrapping, min-width, no ellipsis/maxLines, 200%+ test. (`review-accessibility.md` A11Y-13)
- **[Accessibility]** Sticky can obscure focus; safe-area missing. (`review-accessibility.md` A11Y-14)
- **[Accessibility]** Contrast/color-only gaps. (`review-accessibility.md` A11Y-15)
- **[Counter-speed]** Canonical pending state / who approves inconsistent. (`review-counter-speed.md` M1)
- **[Counter-speed]** Reason label mismatch (`Reason (required for audit)` vs `aria-label` vs shipped). (`review-counter-speed.md` M2; `review-money-safety.md` F4)
- **[Counter-speed]** Blocked reason placement; separate informational vs disabled. (`review-counter-speed.md` M3)
- **[Counter-speed]** Exact validation copy/value format; negative new-balance wrong message; currency drift. (`review-counter-speed.md` M4; `review-money-safety.md` F5/F6)
- **[Counter-speed]** Selected states color-only; missing semantics. (`review-counter-speed.md` M5)
- **[Counter-speed]** Current-balance naming / credit ref / status drift; truncation. (`review-counter-speed.md` M6; `review-money-safety.md` F5/F7)
- **[Counter-speed]** Verbose prefilled sample; `who agreed` vs approval. (`review-counter-speed.md` M7; `review-money-safety.md` F4)
- **[Money safety]** Stable idempotency key not specified; shipped regenerates per attempt. *Fix:* one UUIDv4 `client_operation_id` per logical submission; reuse across retry; server dedupes. (`review-counter-speed.md` M8; `review-money-safety.md` F2)
- **[Counter-speed]** Offline recovery not operationalized. (`review-counter-speed.md` M9; `review-money-safety.md` F9)
- **[Counter-speed]** Rejection recovery not defined; retain draft; **Edit & resubmit**. (`review-counter-speed.md` M10)
- **[Counter-speed]** After-approval settle path; return context; one-tap settle. (`review-counter-speed.md` M11)
- **[Counter-speed]** Mode toggle retention / derived copy. (`review-counter-speed.md` M12)
- **[Money safety]** Server-side re-validation/atomicity not explicit. *Fix:* re-read balance in transaction; re-check at submit + approval; optimistic concurrency; no partial commit. (`review-money-safety.md` F3)
- **[Money safety]** Mandatory reason hygiene. *Fix:* empty start; trim; non-empty; consider min length; disable on empty; canonical label; unprefilled mock. (`review-money-safety.md` F4)

### Low (23)
- Flow 1–4/6 explicit failure beats. (`review-rubric.md` §1)
- Shapes chips vs badges; button-danger/ghost tokens; token prose duplication; source restatement. (`review-rubric.md`)
- `[ASSUMPTION]` / `[NOTE FOR UX]` in final. (`review-rubric.md` §7)
- `.working` scratch duplicate. (`review-rubric.md` §5)
- Mock under-evidence; `ACTIVE` vs `Active`; prefilled sample; unrendered validation. (`review-rubric.md` §5)
- Reduce-motion concrete guidance. (`review-accessibility.md` A11Y-16)
- Retry/refresh/back on cold-load/ineligible. (`review-counter-speed.md` L1)
- `ACTIVE` vs `Active`; raw workflow enum. (`review-counter-speed.md` L2)
- Back accessible name; Esc. (`review-counter-speed.md` L3)
- Concise copy; trim duplicates; readable size. (`review-counter-speed.md` L4)
- Mandatory reason no min length; shipped disable drift. (`review-money-safety.md` F4)
- LKR rendering inconsistent; `Money.format()` default `Rs.`. *Fix:* canonical `LKR`; `Money.format(customSymbol:'LKR')` or `includeSymbol:false` + LKR; scale 100. (`review-money-safety.md` F5)
- Strict `Money.parse` rules not fully spelled out. *Fix:* reference `Money.parse`; no silent rounding; reject >2dp, malformed grouping, scientific notation, overflow, negative/zero. (`review-money-safety.md` F6)
- Canonical glossary/label drift. (`review-money-safety.md` F7)
- `Settle in full` undefined in spine. (`review-rubric.md` §3/§7)
- Story 5.6 / change proposal / shipped screen / `AGENTS.md` not in `sources`. (`review-rubric.md` §7)

### Info (2)
- Mock static; canonical single state; no derived-delta/error/submitting/pending rendering. (`review-money-safety.md` F8; `review-rubric.md` §5)
- Offline/sensitive-action handling not fully pinned. (`review-money-safety.md` F9)

## Mechanical notes
- No broken `{path.to.token}` references found by rubric reviewer.
- Listed `sources` resolve; `mockups/*.html` links resolve; spine-wins-on-conflict stated.
- Canonical DESIGN order and EXPERIENCE required sections present.
- No Mermaid diagrams to validate.
- `mocks/propose-adjustment.html` vs `.working/key-propose-adjustment.html`; scratch duplicate noted.
- `.error` CSS in mock unused; `.blocked` used once; no invalid example.
- Shipped `adjustment_proposal_screen.dart`, `correction_dao.dart`, `Money`, PRD FR-22/FR-23, Story 5.6, `AGENTS.md`, `spec-5-6`, sprint-change proposal consulted as conflict evidence; not all listed in `sources`.
- Static review only; no Flutter runtime, rendered contrast, screen reader, keyboard, offline, or server-enforcement verification.
- `applyImmediately` for immediate apply vs pending modes conflicts; `applyImmediately` should not leak into payment-correction handling.

## Reviewer files
- `review-rubric.md`
- `review-accessibility.md`
- `review-counter-speed.md`
- `review-money-safety.md`
