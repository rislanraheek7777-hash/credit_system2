# Counter-Speed Review — Propose adjustment (UX spine + mock)

**Target.** Propose adjustment spine in `EXPERIENCE.md` (IA row; Component Patterns → Propose adjustment; State Patterns → Propose adjustment states; Key Flow 5b; invented section "Propose Adjustment Screen"; Voice and Tone; Accessibility Floor; Permission-Aware UI) + `DESIGN.md` ("Propose adjustment" component tokens; sticky-action-bar; validation-message; blocked-message; Do's/Don'ts) + mock `mockups/propose-adjustment.html` (identical to `.working/key-propose-adjustment.html`).
**Shipped evidence (not target, used to confirm confusion).** `lib/features/customers/presentation/adjustment_proposal_screen.dart`, `epics.md` Story 5.6, `.memlog.md`, project `AGENTS.md`.
**Review lens (user criteria).** counter-speed; concise factual copy; fewer clicks; one-thumb mobile; sticky action; default Amount + direction; clearer current balance; clearer adjustment type; clearer validation; clearer audit wording.
**Date.** 2026-11-27. **Reviewer.** Subagent review (read-only; no artifacts modified).

---

## Summary

The spine is directionally strong: single column, sticky full-width submit, default **Amount + direction**, live current→adjustment→after-approval preview, mandatory reason, integer-minor-units money, explicit blocked reasons, "no optimistic balance", and clear pending-approval semantics. It is *not yet* maximal counter-speed. Main gaps: **non-canonical/conflicting labels** for adjustment type and pending state; **current balance and preview scroll away** (only the button is sticky); **validation/blocked states are specified but not rendered** in the mock; **error recovery** (placement, announcement, retain, retry, idempotency, offline, rejection) is partly asserted but not operationalized; **fewer-clicks conflicts with a mandatory second-actor approval** whose UI/self-approval rules are undefined; **sticky bar lacks safe-area/keyboard handling and no inline blocked reason**; **audit wording** names a label but not pre-submit consequence, success copy, or approval audit. It also **contradicts shipped code and Story 5.6** (immediate-apply + owner-approved + no direction column) and **promises `bmad-correct-course`** without resolving it here.

### Severity counts

| Severity | Count |
|---|---|
| **High** | **7** |
| **Medium** | **12** |
| **Low** | **4** |
| **Total findings** | **23** |

---

## Findings

### High

| ID | Area | Finding | Recommendation |
|---|---|---|---|
| **H1** | Clearer adjustment type / canonical terms | Adjustment type uses non-canonical, drifting names. Spine canonical event types `adjustment_credit` / `adjustment_debit`; mock direction cards **Reduce balance** / **Increase balance**; shipped app uses section "Adjustment type" + **Settle the balance** / **Increase the balance**; derived mode uses "forgiveness (credit)" / "increase (debit)"; Story 5.6 says `credit`/`debit` and shipped applies `balance_cents += amount`. Spine also warns not to rename **Settle in full**, yet shipped uses "Settle the balance". Violates spine "canonical glossary terms exactly (no synonyms)" + requirement. | One canonical pair everywhere: section "Adjustment type" → **Reduce balance** (`adjustment_credit`, partial forgiveness) / **Increase balance** (`adjustment_debit`, e.g. undercharge). Never use "Settle the balance"; reserve **Settle in full** for payment. Keep event names `adjustment_credit`/`adjustment_debit`; drop bare `credit`/`debit` user labels. Default **Reduce balance** for the partial-forgiveness flow. |
| **H2** | Clearer current balance / one-thumb / sticky | Only the button is sticky. Spine requires current balance always visible + "keep preview visible while entering"; mock renders **Outstanding balance** in a scrollable card and `balance-preview` in scrollable content; sticky bar pins only **Submit for approval**. On a small phone with the keyboard open, staff entering **Amount** cannot see current balance or **Balance after approval**. | Pin a compact strip above the sticky action: **Current balance … → Balance after approval …** (mono). Keep full `balance-preview` in body; scroll padding under it; don't hide it. |
| **H3** | Clearer validation (rendering) | `validation-message`, `blocked-message`, `.error`, `.blocked` exist as tokens/CSS, but mock markup renders no invalid field, no blocked-submit, no `role=status` for validation; spine claims mock shows "one canonical state plus validation/preview". State list is longer than what's demonstrable. | Render at least one invalid example + one blocked example in mock; keep classes; specific rule + current value; text + icon, not color-only; show which field is invalid. |
| **H4** | Error recovery | "Inline validation", "inline errors announced", "retain inputs on error", "server error retained", "no silent success" are asserted, but not operationalized. Shipped app puts `_error` red text at top of scroll, no `role=alert`, no focus move, no retry, `_isSubmitting` reset only. User at sticky submit may not see failure. | Inline error under field + short summary pinned at sticky; `role=alert`/`aria-live`; move focus; retain all inputs; explicit **Retry** on server error; re-enable submit; no silent clear; no silent success. |
| **H5** | Fewer clicks / pending-approval conflict | Spine promises counter-speed/fewer clicks but chooses **pending any-user approval** (propose → pending → approve → settle), while shipped applies immediately (`applyImmediately: true`, no owner approval) and Story 5.6 says **owner-approved**; correction-pending machinery + "Correction Approval Queue (owner)" + `approveCorrections` wording conflict. Approval UI location, whether proposer may self-approve, rejection-reason re-propose, and single-tap approve are undefined. Spine itself defers `bmad-correct-course`. | Resolve scope via `bmad-correct-course` before build. If pending approval stays, pin adjustments + choice: define approval surface (single-tap **Approve** / **Reject** on lock banner or queue), explicitly allow/disallow proposer self-approval in v1, reduce taps, and state the fewer-clicks trade-off. |
| **H6** | Sticky action / one-thumb mobile | `.sticky { position: fixed; bottom:0; … }`, 48px target, full-width, hairline; spine says safe-area aware. Mock has no `env(safe-area-inset-bottom)`, no keyboard avoidance, content padding 96px, **blocked-message not inside sticky**, no disabled visual, no submitting spinner/label in mock. | Safe-area inset; keyboard-aware bottom; full-width 48px submit; keep current blocked reason adjacent to button; show disabled vs enabled; **Submitting…** + spinner + disabled while in-flight; don't cover last field. |
| **H7** | Clearer audit wording | Reason label **Reason (required for audit)** + hint "Why? Include who agreed and evidence." + spine "immutable audit records actor, target credit, pre/post balance, reason; append-only". But no concise **pre-submit consequence**, no success/pending audit copy, no approval audit (approver, timestamp, rejection reason, lock lifted), no canonical pending label; mock shows nothing about audit beyond the label; shipped uses "Business explanation (mandatory)". | Concise factual: pre-submit "No balance change until approved. Payments on this credit lock while pending. Reason saved permanently." Success **Pending approval** + what's locked + who can approve. Audit line: saved actor, target credit, amount, pre/post balance, reason, timestamp; approval/rejection + reason append-only. Keep one label **Reason (required for audit)**. |

### Medium

| ID | Area | Finding | Recommendation |
|---|---|---|---|
| **M1** | Canonical pending state / who approves | Pending named `pending_approval`, **Pending approval**, `Correction pending`, `Correction Pending Approval`, "correction-pending lock", "no pending correction", "payments blocked … while pending approval"; IA says **Correction Approval Queue** owner while spine says any active user may approve/reject adjustments; AGENTS says any active user may approve/reject pending corrections; payment corrections say owner. | One canonical pending label **Pending approval**; one canonical lock label; separate payment-correction wording; state approval authority precisely per object; reuse one queue/label. |
| **M2** | Reason label consistency | Spine label **Reason (required for audit)**; mock adds `aria-label="Reason required for audit"`; shipped "Business explanation (mandatory)" + "Why is this adjustment proposed?" + error "A mandatory business explanation is required." AT name ≠ visible label. | Single visible label; no overriding `aria-label`; same string in error; keep hint short. |
| **M3** | Blocked-submit reason placement | `blocked-message` = reason submit disabled; spine "blocked reason explains disabled submit"; mock's only `.blocked` is pre-submit "Payments are blocked … while pending approval. Any active user can approve/reject." (not a reason submit is disabled); blocked reason not near sticky; missing-reason handling differs (spine: disabled; shipped: tap→error). | Always show current blocking reason next to disabled button; pick one: disabled + blocked **or** tap→inline (don't require scrolling); concise; separate informational pending note from blocked. |
| **M4** | Exact validation copy / value format | Errors split invalid amount / exceeds balance / negative resulting balance / no-op / invalid money; shipped derive-mode returns "The forgiven amount cannot exceed the outstanding balance." for a **negative** new balance (wrong rule); spine says no-op "cannot equal current balance"; currency drift: `LKR 25,000.00` vs `50,000 LKR` vs `Money.format()`; "positive amount integer minor units" vs LKR 2-decimal input. | Exact short strings: "Amount must be > LKR 0.00", "Cannot exceed current balance LKR 25,000.00", "New balance cannot be negative", "No change — already LKR 25,000.00", "Enter a valid amount (2 decimals)". One `Money.format()`; say "Enter LKR; stored as integer minor units." |
| **M5** | One-thumb / a11y selected states | Segmented **Amount + direction** active = accent text + soft bg; direction selected = accent border + soft bg; no check icon; segmented uses `role=tablist` but buttons lack `role=tab`/`aria-selected`; radios not in `radiogroup`; no `aria-label` on back "←"; disabled not visually shown in mock. | Add check icon; `role=tab`+`aria-selected` / `radiogroup`+`radio`; keyboard arrows; visible focus; disabled styling; no color-only; `aria-label="Back"`. |
| **M6** | Current-balance naming / credit ref | Summary "Outstanding balance"; preview "Current balance" + "Balance after approval"; shipped "Outstanding Balance" + "Balance after submit" + truncated `id.substring(0,8)…` + raw uppercase status; mock `ACTIVE`. | Canonical **Current balance** + **Balance after approval**; full human-readable credit ref (LN-1042 + customer); canonical status **Active**; no truncation. |
| **M7** | Concise copy / sample reason | Mock prefills **Reason** with verbose sample "Customer negotiated partial forgiveness at settlement; manager agreed; receipt note attached."; hint "Why? Include who agreed and evidence." but any active user may approve/reject; proposer ≠ approver; "manager agreed" implies required manager; direction subtitle + max hint + amount triplication duplicate facts. | Empty field + short placeholder; "who agreed" = customer/manager consent for audit, not approval requirement; de-duplicate; keep copy factual and short. |
| **M8** | Error recovery / idempotency | Spine requires idempotent submit key + server-error retained + retry; shipped generates new `Uuid().v4()` **per submit**. On retry after unknown server result, new key can double-post pending proposal. | Generate key once per proposal; reuse on retry; disable in-flight; explicit Retry; verify then re-enable. |
| **M9** | Offline recovery | Spine lists "offline/sensitive-action blocked if applicable"; project says sensitive actions blocked offline; no message, retained-input, retry-on-reconnect, or no-queue behavior. Mock has no offline state. | Offline → blocked-message; retain inputs; no optimistic balance; explicit retry on reconnect; adjustment not silently queued. |
| **M10** | Rejection recovery | Rejected lifts lock; "rejects with reason"; no rejected-state copy for proposer, approver reason display, draft retention, or one-tap re-propose/edit. | On rejected show reason + who/when; keep draft; offer **Edit & resubmit**; no balance change; restore context. |
| **M11** | Fewer clicks after approval | Flow 5b ends "staff settles remainder via normal payment/settle path"; no return context, no one-tap **Settle in full**/Record Payment, no retained attempted payment; **Settle in full** not to be renamed. | After approval return to credit with updated balance + one-tap settle/pay; keep context; don't rename **Settle in full**. |
| **M12** | Mode toggle friction | Segmented **New effective balance** second path; switching modes doesn't say inputs are retained/converted; **Amount + direction** vs **New effective balance** copy long; derived-delta wording. | Keep entered values on toggle (or convert); short hints; derived line "Derived: −LKR 1,500.00 Reduce balance"; default **Amount + direction**. |

### Low

| ID | Area | Finding | Recommendation |
|---|---|---|---|
| **L1** | Recovery | Cold-load skeleton + not found + ineligible; no explicit retry/refresh/back. | Add retry + back; ineligible shows exact blocking condition. |
| **L2** | Labels | `ACTIVE` vs canonical **Active**; raw `status`/`workflowStatus` in shipped. | Canonical status text; don't expose raw workflow enum at counter. |
| **L3** | A11y | Back "←" no accessible name; Esc-back claimed in spine, not shown. | `aria-label="Back"`; Esc. |
| **L4** | Concise copy | Verbose direction subtitles + triple amount hints + `.label` styling; meta 12px. | Trim duplicates; keep rule + value once; readable size. |

---

## Counter-speed checklist (verdict)

| User criterion | Verdict | Note |
|---|---|---|
| Counter-speed | Partial | Single screen + no optimistic balance + clear preview, but pending second-actor approval + verbose copy + unclear pending naming slow the counter (H5, M1, M7, L4). |
| Concise factual copy | Partial | Spine asks for it; mock still verbose + prefilled sample + raw status; shipped verbose (M4, M7, L2, L4). |
| Fewer clicks | Partial | Default mode + sticky submit + no confirm dialog help; mandatory approval + after-approval settle + mode toggle + unclear blocked add taps (H5, M11, M12, M3). |
| One-thumb mobile | Partial | Single column + 44/48px + bottom sticky; safe-area/keyboard + pinned balance + in-sticky blocked + selected a11y gaps (H2, H6, M5). |
| Sticky action | Partial | Full-width sticky submit + correct label; incomplete (safe-area, keyboard, blocked-inside, disabled/submitting) (H6). |
| Default Amount + direction | Met | Segmented default active; shipped `_mode = amountAndDirection`. Default **direction** not explicitly pinned (suggest Reduce balance for flow 5b) (H1). |
| Clearer current balance | Partial | Mono + always-visible requirement; can scroll away; naming drift (H2, M6). |
| Clearer adjustment type | Gap | Conflicting labels + events + shipped + story (H1, M1, M4, M6). |
| Clearer validation | Partial | Rules + value + inline + blocked + not-color-only; not rendered in mock; some shipped strings wrong; placement/announcement (H3, M3, M4, H4). |
| Clearer audit wording | Partial | Label + immutable facts; missing concise pre-submit consequence + success + approval audit + canonical pending + label match (H7, M1, M2, M10). |

---

## Error-recovery issues (focused)

1. **Where errors appear.** Shipped renders `_error` at top of scroll; sticky submit at bottom; no `role=alert`, no focus move, no scroll-to-error → user can't see failure. (H4)
2. **Retention.** Spine retains inputs/reason on error; no conversion loss on mode toggle; retained on rejected not specified. (H4, M10, M12)
3. **Retry + idempotency.** No explicit retry; new key per submit risks duplicate pending proposal on unknown server result. (M8, H4)
4. **Offline.** Blocked but no retained input / retry-on-reconnect / no silent queue. (M9)
5. **Server error.** Message retained + inputs retained; no retry affordance; ensure re-enable + no silent success. (H4, M8)
6. **Blocked vs invalid.** `blocked-message` vs `validation-message` conflated in mock; reason not at action. (M3, H3)
7. **Wrong validation copy.** Negative new balance reports "forgiven amount cannot exceed balance"; no-op vs negative vs exceeds wording; currency format. (M4)
8. **Rejection.** Reason shown for approver; proposer recovery/re-propose undefined. (M10, H5)
9. **Ineligible/not-found/cold-load.** Recovery minimal. (L1)
10. **Pending lock.** Pending blocks payments + adjustments on that credit; after approve/reject lock lifts; naming + who-can-clear confusing. (M1, H5, H7)

---

## What's working (keep)

- Single-column always; app bar; back; scrollable; **sticky full-width primary**; max readable web width; no two-pane.
- **Amount + direction** default; explicit **Reduce balance**/`adjustment_credit` + **Increase balance**/`adjustment_debit`; positive integer minor units; LKR; max hint; numeric keypad.
- **New effective balance** optional; `0.00` allowed to reduce to zero; cannot be negative; cannot equal current; derived delta + direction.
- Live `balance-preview`: current → adjustment → **Balance after approval**; informational; **no optimistic balance**; no change until approval.
- Current balance + status + eligibility + `Correction pending` requirement visible; exact ineligible reasons; active/overdue + positive balance + no pending correction + active user + tenant scope.
- Mandatory non-empty trimmed **reason**; retain on error; canonical hint direction; not auto-cleared.
- Inline specific validation + `blocked-message`; not color-only; no silent success; submit disabled invalid/in-flight/no-op/ineligible/pending/missing; **Submit for approval**; spinner + disabled; idempotent key required; server error retained.
- **Pending approval** (not applied); payments locked on that credit; any active user may approve/reject in v1 (per spine); rejected-with-reason; lock lifted; immutable append-only audit actor/target/pre-post/reason; **Settle in full** not renamed; **Propose adjustment** separate from payment.
- Accessibility floor claimed: labels, tab order, Enter submit, Esc, focus, 44px, SR labels, inline errors announced, color+text, dynamic type, no truncation, reduce motion, no color-only.

---

## Recommended canonical copy (concise factual)

- Title: **Propose adjustment**
- Summary: `Credit LN-1042 · Kasun Perera · Current balance LKR 25,000.00 · Active · Eligible`
- Adjustment type: **Reduce balance** (`adjustment_credit`) / **Increase balance** (`adjustment_debit`)
- Amount: **Amount** · `LKR` · `e.g. 1,500.00` · `Max LKR 25,000.00` (reduce only)
- Preview (pinned): `Current balance … → −LKR 1,500.00 Reduce balance → Balance after approval …`
- Reason label: **Reason (required for audit)** · hint `Who agreed? What evidence?`
- Consequence: `No balance change until approved. Payments on this credit lock while pending. Reason saved permanently.`
- Blocked: `Submit disabled: <reason>` · `Reason required` · `Cannot exceed current balance LKR 25,000.00` · `No change`
- Submit: **Submit for approval** → **Submitting…** → **Pending approval**
- Pending: `Pending approval — no balance change. Payments locked. Any active user can approve or reject.`
- Rejected: `Rejected: <reason>. No balance change. Lock lifted.` + **Edit & resubmit**
- Audit: `Saved permanently: actor, credit, amount, pre/post balance, reason, timestamp, approval.`

---

## Required follow-ups

1. **`bmad-correct-course`** (spine itself requests): resolve Propose-adjustment semantics vs shipped immediate-apply + Story 5.6 owner-approval + correction-pending machinery; pin canonical names (H1, H5, M1); align 2026-11-26 decisions.
2. Update mock to render **validation-message** + **blocked-message** + **disabled/submitting** + **safe-area sticky** + **pinned current→after strip**; remove prefilled verbose sample; fix `role=tab/radio` semantics (H3, H4, H6, M5, M7).
3. Operationalize error recovery in spine: retain + inline + announce + focus + retry + idempotency-reuse + offline + rejected re-propose (H4, M8, M9, M10).
4. Tighten audit + consequence + pending copy; canonical pending/lock labels (H7, M1, M2, M10).
5. Reduce clicks: pinned blocked reason; no extra confirm; preserve toggle inputs; after-approval one-tap settle; single canonical labels (M3, M11, M12, H5).
6. Fix exact validation strings incl. negative new-balance message; one `Money.format()`; canonical status (M4, M6, L2).

---

**File.** `C:\projects\credit_system\_bmad-output\planning-artifacts\ux-designs\ux-credit_system-2026-11-05\review-counter-speed.md`
