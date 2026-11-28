---
name: Credit System
status: final
sources:
  - {planning_artifacts}/prds/prd-credit_system-2026-10-13/prd.md
  - {planning_artifacts}/briefs/brief-credit_system-2026-10-13/brief.md
  - {planning_artifacts}/briefs/brief-credit_system-2026-10-13/addendum.md
updated: 2026-11-27
---

# Credit System — Experience Spine

## Foundation
Multi-surface: Flutter Web (counter terminal) + Flutter Mobile (camera capture, on-the-go). `DESIGN.md` is the visual identity reference; this spine owns behavior, states, interactions, accessibility, and journeys. UI system: Flutter Material 3 with brand layer overrides per DESIGN.md tokens. Single-tenant per shop; users belong to one shop at a time; shop context is implicit after login. Offline-capable via local append-only queue with idempotent server sync.

## Information Architecture
| Surface | Reached from | Purpose |
|---|---|---|
| Login | App open | Authenticate; offline indicator; new shop entry |
| Dashboard (Owner) | Login (owner) | Daily cash reconciliation, portfolio overview, pending correction queue, pending-disbursement worklist |
| Customer Search | Nav / dashboard | Search customers by NIC/phone/name; entry to registration/profile |
| Customer Registration | Search (no match) / FAB | Create profile with photo capture |
| Customer Profile | Search result | Contact summary (RBAC-masked) + credits grouped by status |
| Credit Creation Wizard | Customer profile / search | Term + principal + optional item receipts + review + submit |
| Pending Disbursement Worklist | Dashboard / nav | Non-destructive list of undisbursed agreements |
| Disbursement Confirmation | Worklist / credit | Confirm cash handover, finalize due date |
| Credit Details | Customer profile / overdue queue / credit lists | Agreement at a glance: outstanding-balance hero, collateral custody, payment history, follow-up notes; entry to Record Payment, Disbursement, Handover |
| Payment Recording | Customer profile → credit / Credit Details | Amount entry, balance preview, overpayment block |
| Receipt View | After payment / history | Immutable receipt, reprint, PDF |
| Collateral Handover | Customer profile → settled credit | Per-item verify & confirm return; partial pickup |
| Overdue Review Queue | Dashboard (owner) | Badged list, filters, follow-up logging, extension, resolution |
| Correction Request | Payment receipt | Submit correction with mandatory reason |
| Propose adjustment | Credit Details / settle flow | Any active staff account proposes debit/credit adjustment with mandatory reason; posts `pending_approval`; payments locked on that credit while pending; any active user may approve/reject in v1; no balance change until approval; single-column **Propose adjustment** screen; see `mockups/propose-adjustment.html`. [NOTE FOR UX] Conflicts with current shipped immediate-apply `adjustment_proposal_screen.dart` and Story 5.6 owner-approval wording; reconcile via `bmad-correct-course` before `bmad-build`. |
| Correction Approval Queue | Dashboard (owner) | Approve/reject with reason |
| Shop Profile | Settings | Business identity, branding, timezone, currency format |
| Staff Management | Settings (owner) | Accounts + 14 permission toggles |
| Audit Log Viewer | Settings (permission) | Append-only trail viewer |
| Reports | Dashboard/owner | PDF/CSV exports |
| Platform Admin | Separate entry | Tenant provisioning/infra (restricted) |

Mobile collapses sidebar to bottom nav; dialogs become full-screen sheets on small viewports. Modal stacks one level deep.

## Voice and Tone
Microcopy is concise, factual, and action-oriented. Use canonical glossary terms exactly (no synonyms). Error messages state the rule and the value (e.g., "Payment cannot exceed current outstanding balance of 50,000 LKR."). Confirmations repeat the consequence. Owner-only actions state required role. Avoid jargon beyond glossary. Receipts are formal and immutable. [ASSUMPTION] English only in V1; i18n not required by PRD.

## Component Patterns (behavioral)
- **Search**: debounced 300ms, min 2 chars, shop-scoped; empty state with icon + text.
- **Forms**: mandatory fields block submit; inline validation; pre-save photo preview with retake.
- **Credit Details**: single-agreement "everything at a glance" surface. Balance hero (outstanding in mono, paid-progress bar vs principal, due-date pill with days remaining/overdue). Actions: Record Payment and Correction Request (available to every active account; Record Payment hidden/disabled when correction-pending lock active — lock banner shown instead), Confirm Disbursement (only in Pending Disbursement), Reprint Ticket, **Propose adjustment** (any active staff proposes → pending approval; any active user approves/rejects in v1; blocked while an adjustment proposal is pending). Collateral section lists item receipts with per-item custody badge. Payment history is reverse-chronological with receipt #, actor, running balance; reversed entries shown struck-through with link to reversal. Follow-up notes (overdue) reverse-chronological with actor/timestamp. PII masked for unauthorized staff; no cross-tenant data. Entry points: customer profile, overdue queue, credit lists.
- **Multi-select credit**: explicit selection dialog when >1 actionable credit; single proceeds directly.
- **Payment**: amount parses to Money; validates 0 < amount ≤ balance; shows new balance preview; idempotent submit disables button while in flight.
- **Propose adjustment**: single-column; concise factual microcopy; current balance + status + eligibility visible; **Amount + direction** default; optional **New effective balance**; positive amount integer minor units; reduce balance = `adjustment_credit`, increase balance = `adjustment_debit`; live preview current → adjustment → balance after approval; derived delta shown for new-effective-balance mode; mandatory non-empty reason for audit; inline validation with exact rule + current value; blocked reason explains disabled submit; submit disabled while invalid/in-flight; idempotent submit key; no optimistic balance; submit label **Submit for approval**; pending state **Pending approval**; payments locked on that credit; any active user may approve/reject in v1; no balance change until approval; immutable audit records actor, target credit, pre/post balance, reason; retain inputs on error; counter-speed copy; one-thumb sticky action on mobile. See `mockups/propose-adjustment.html`.
- **Receipt**: generated after commit; PDF failure reported separately; reprint preserves original identity + reprint watermark.
- **Collateral handover**: per-item checkbox/confirm; partial pickup leaves others In Custody; all returned → Closed/Completed.
- **Exceptions**: request (staff) + approve (owner) with mandatory reason; blocks creation until approved/rejected.
- **Overdue queue**: badge + days-overdue counter; filters by due date/balance; follow-up notes reverse chronological.

## State Patterns
- Credit financial statuses: Active (Pending Disbursement), Active, Overdue, Settled (Items Pending Handover), Closed / Completed, Closed (Collateral Exception), Cancelled / Undisbursed.
- Custody states per item: In Custody, Returned, Exception / Held.
- Correction states: Correction Pending Approval → Approved (reversal posted) / Rejected (lock lifted).
- **Propose adjustment states**: cold-load skeleton; empty/ineligible credit not found; ineligible status/balance; correction-pending lock; invalid amount; amount exceeds balance; negative resulting balance; no-op new effective balance; missing mandatory reason; invalid money; submitting; server error; pending approval; approved; rejected; offline/sensitive-action blocked if applicable. No silent success; no optimistic balance; no color-only error.
- Photo exception states: Pending → Approved/Rejected.
- Pending-disbursement: non-destructive worklist; never auto-cancelled.
- Correction-pending lock: blocks new payments only on affected credit.
- Item receipts are optional at origination. A settled credit with zero item receipts has no handover step and resolves to `Closed / Completed`.
- Credit Details renders the derived overall status. `Settled (Items Pending Handover)` swaps the primary action to "Verify & Return Items"; `Closed / Completed` and `Cancelled / Undisbursed` render read-only with no Record Payment affordance. Correction-pending lock blocks Record Payment on that credit only and shows an explicit banner.

## Interaction Primitives
- Tap/click to select; long-press not required.
- Swipe not used for destructive actions (accessibility).
- Keyboard: tab order, Enter to submit, Esc to close dialogs, arrow keys in lists.
- Date pickers for due dates and extensions.
- Numeric monetary input with decimal support; max hint = current balance.
- Camera capture + file upload with preview.
- Drag-and-drop not required.
- Confirmation dialogs for irreversible/owner actions.

## Accessibility Floor
- Keyboard navigable all surfaces; visible focus rings.
- Color never sole carrier of status (text + icon).
- Touch targets ≥44px; spacing ≥8px between interactive elements.
- Screen-reader labels for icons, badges, photo previews.
- Inline, specific error messages; no color-only error indication.
- Receipts printable/PDF for assistive tech; monospace amounts.
- [ASSUMPTION] No explicit WCAG level in PRD; target WCAG 2.1 AA for web.

## Key Flows
1. **New customer + credit origination (UJ-1)** — Kasun searches NIC → no match → registers (name, phone, address, photo) → creates credit (30/60/90 or custom, principal) → optionally adds item receipts (category, description, condition, estimated value, weight if gold, ≥1 photo each) → reviews summary → submits (idempotent) → verifies cash handover → confirms disbursement → printable agreement/ticket with zero-interest disclosure.
   - Climax: all required fields validated; each attached item receipt has a photo; creator + disbursing user/timestamp recorded; printable ticket.
2. **Returning partial payment (UJ-2)** — search → select target credit among multiple → enter amount → validation + balance preview → submit (idempotent) → receipt print; reprint preserves original identity + reprint audit.
   - Climax: balance updated, receipt #RCP generated.
3. **Full settlement + collateral handover (UJ-3)** — final payment → balance 0 → Settled; items remain In Custody; verify against original photos/weights → per-item confirm return; partial pickup supported; all returned → Closed/Completed.
4. **Credit review at the counter** — Kasun opens Credit #LN-1042 from Sunil's profile → scans outstanding-balance hero, due-date pill, collateral custody badges, and last receipts → taps Record Payment (or logs a follow-up note when overdue). Owner sees Extend Due Date inline.
   - Climax: correct credit selected, balance verified against receipts, action taken in one screen — no navigation to a separate ledger.
5. **Payment correction (UJ-4)** — request correction with mandatory reason → correction-pending lock on that credit → owner approves (reversal posted, lock lifted) or rejects with reason → repost correct payment.
5b. **Partial forgiveness at settlement / Propose adjustment** — staff proposes a credit adjustment (forgiven amount, or new effective balance from which the delta is derived) with mandatory reason → correction-pending lock on that credit → any active user approves (immutable `adjustment_credit` posted, lock lifted) or rejects with reason → staff settles the remainder via the normal payment/settle path.
6. **Overdue review + extension (UJ-5)** — auto-overdue badge at local midnight after due date → owner queue review → call borrower → extend due date with reason → status resets to Active; promise-to-pay logging; structured resolutions.

## Inspiration & Anti-patterns
- Inspiration: digitized paper logbooks/receipts; collateral-first lifecycle; shop branding on receipts.
- Anti-patterns to avoid: manual arithmetic errors, untraceable edits, lost receipts, marking settled while items unreturned, overpayments/duplicates, cross-tenant leaks, unauthorized PII access, silent transaction overwrite, automated collateral seizure, interest/fee automation, floating-point money.

## Responsive & Platform
- Mobile: single column, bottom nav, camera-first photo capture, large touch targets.
- Web counter: denser tables, keyboard shortcuts, two-column form+preview, max 1200px.
- Breakpoints: sm <600px (mobile), md 600–1024px (tablet), lg >1024px (desktop).
- Printing: thermal slip (58/80mm) and laser (A4) templates; PDF export; reprint watermark.

## Invented Sections
### Offline & Sync
Local append-only queue records events first; server audit trail appended on sync; local not authoritative. Idempotency keys prevent duplicates on retry; server returns original receipt. Pending-disbursement agreements never auto-expire; non-destructive worklist surfaces them.

### Permission-Aware UI
14 toggles are retained; 12 drive visibility/actions. `recordPayments` and `requestCorrections` are non-enforcing in v1 (2026-11-26): payment recording, correction requests and adjustment proposals are offered to every active account. Unauthorized users still see masked PII and no action buttons for the enforcing permissions. Server-side enforcement covers tenant isolation and the 12 enforcing toggles; the two exceptions are a documented accepted risk, not UI-only enforcement.

### Receipts & Audit
Immutable snapshots at payment confirmation capture shop profile, amounts, balances, timestamps, actor. Reprint adds `*** REPRINT ***` + reprint timestamp + audit entry. Audit trail append-only; no edit/delete even by owner/admin.

### Propose Adjustment Screen
**Surface.** `Propose adjustment`, reached from Credit Details / settle flow; backed by `lib/features/customers/presentation/adjustment_proposal_screen.dart`. **Layout.** Single column always; app bar; back; scrollable content; sticky full-width primary action on small screens; max readable width on web; no two-pane requirement. **Goal.** Counter-speed, fewer clicks, exact money, clear consequence, audit-safe.

**Header & summary.** Canonical title **Propose adjustment**. Summary card (`adjustment-summary`): credit reference; outstanding balance in mono LKR; status pill; workflow; eligibility; `Correction pending` lock if applicable. Current balance is always visible. No floating-point; integer minor units; `Money.format()`.

**Adjustment input.** Segmented control: **Amount + direction** (default) / **New effective balance**. 
- Amount + direction: positive amount, `LKR`, `e.g. 1,500.00`, max hint when reducing; direction radio cards **Reduce balance** (`adjustment_credit`, partial forgiveness; cannot exceed outstanding; cannot go below zero) / **Increase balance** (`adjustment_debit`, e.g. undercharge). 
- New effective balance: final balance after approval; `0.00` allowed to reduce to zero; cannot be negative; cannot equal current balance; system derives positive adjustment and direction; show derived delta. 
Do not rename **Settle in full** payment action; **Propose adjustment** is separate forgiveness/adjustment, not payment.

**Preview.** `balance-preview`: current balance → adjustment (reduce/increase, derived if applicable) → **Balance after approval**. Preview is informational; no optimistic balance; no balance change until approved. Keep preview visible while entering. 

**Reason.** Mandatory non-empty business explanation; label **Reason (required for audit)**; trim; no empty; retain text on error; concise hint **Why? Include who agreed and evidence.** Counter-speed copy; no extra clicks. Audit records actor, target credit, pre/post balance, reason; append-only; no edit/delete.

**Validation.** Inline; specific rule + current value; `validation-message` for errors; `blocked-message` for disabled-submit reason; don't show only color; don't silently clear; submit disabled if invalid/in-flight/no-op/ineligible/pending correction/missing reason; submit label **Submit for approval**; submitting disables + spinner; idempotent submit key; server error retained; no silent success.

**Eligibility.** Only active or overdue credits; positive outstanding balance; no pending correction; active user; tenant scoped. Blocked reason exact. Pending correction lock blocks new adjustments and payments on that credit only.

**Outcome.** Successful submit → `pending_approval`, not applied balance; clear confirmation; payments locked; any active user may approve/reject in v1; no separate owner-only requirement in this redesign. [NOTE FOR UX] Current shipped `adjustment_proposal_screen.dart` applies immediately (`applyImmediately: true`) and says no Shop Owner approval; Story 5.6 says pending owner approval. Reconcile with `bmad-correct-course` before `bmad-build`; this spine reflects Raheek's 2026-11-27 UX choice.

**Accessibility.** Labels; tab order; Enter submit; Esc back; visible focus; touch targets ≥44px; screen-reader labels; inline errors announced; color + text; dynamic type; no truncation; reduce motion; keyboard numeric input; no color-only status. 

**Visual reference.** [mockups/propose-adjustment.html](mockups/propose-adjustment.html) illustrates one canonical state plus validation/preview; spine wins on conflict.

### Credit Details Screen
Single-agreement overview surface (balance hero + collateral custody + payment history + follow-ups). Composition confirmed 2026-11-17: mobile single-column, web counter two-column (form/summary left, payments/notes right, max 1200px). Visual references: [mockups/credit-details-mobile.html](mockups/credit-details-mobile.html) · [mockups/credit-details-web.html](mockups/credit-details-web.html). Spines win on conflict with mocks.

### Overdue Governance
Auto-transition at 00:00 local day after due date if balance >0. Owner-only extension with mandatory reason; original due date + extension chain preserved. Promise-to-pay dates surface reminders. Resolutions: under review, written off (owner), collateral retained/legal dispute (owner). No automated seizure.
