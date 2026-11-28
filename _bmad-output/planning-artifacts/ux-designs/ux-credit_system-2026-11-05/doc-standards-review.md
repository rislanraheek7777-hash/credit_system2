# Doc standards review — structure + prose

**Directive:** `skill:bmad-review lenses=structure,prose`
**Content class:** docs
**Purpose/audience read:** These documents help UX reviewers and downstream builders use one Credit System design/experience contract.
**Style guide:** Microsoft Writing Style Guide. **Reader type:** humans.
**Structure model:** Reference/Database + Explanation hybrid. UX spines need canonical tokens + complete sections plus prose rationale; random access matters. Shape fit is strong, but density can be improved.
**Word counts:** `EXPERIENCE.md` total **2381** words; `Propose Adjustment Screen` **427** words; `DESIGN.md` total **1044** words; `Components` **291** words. Counts from `word_metrics.py`.

## Structure findings

| Pass | Original Text | Revised Text | Changes |
|---|---|---|---|
| structure | `EXPERIENCE.md` repeats Propose adjustment across IA row + Component Patterns + State Patterns + Flow 5b + invented section + DESIGN component. | Keep authoritative **Propose Adjustment Screen**; make other rows concise references. | CUT/MERGE duplicate rules; saves hundreds of words; one source of truth. |
| structure | `DESIGN.md` has conflicts: card padding 24px vs token 20px vs mock 16px; app bar flat vs gradient; balance hero 32/40px un-tokenized. | Commit tokens and reference them; remove conflicting prose px. | CONDENSE; improves downstream contract. |
| structure | `EXPERIENCE.md` Flow 5b is one sentence. | Numbered named-protagonist flow with climax + approve/reject + failure. | MOVE/expand within Key Flows; improves comprehension. |
| structure | State coverage exhaustive only for Propose adjustment + Credit Details. | Add compact per-surface state table or `inherits global + N/A`. | Add scaffolding; not recommended to bloat every row. |
| structure | `[ASSUMPTION]`, `[NOTE FOR UX]`, open conflicts in final. | Triage; either resolve or keep `status` not final until blocker resolved. | QUESTION; preserve honesty. |
| structure | `.working/key-propose-adjustment.html` scratch duplicate of promoted mock. | Keep `.working` scratch; link only `mockups/propose-adjustment.html`. | CUT noise. |

## Prose findings

| Pass | Original Text | Revised Text | Changes |
|---|---|---|---|
| prose | `ACTIVE` | `Active` | Canonical status casing. |
| prose | `Correction pending` / `Correction Pending Approval` / `pending_approval` / `Pending approval` variants | One user-facing **Pending approval**; machine `pending_approval`; state **Correction Pending Approval**; lock **Correction-pending lock**. | Consistent terminology. |
| prose | `Reduce balance` / `Settle the balance` / `Settle in full` / `adjustment_credit` / `credit` | **Reduce balance** (`adjustment_credit`); **Increase balance** (`adjustment_debit`); reserve **Settle in full** for payment. | Canonical labels; no synonyms. |
| prose | `Reason required for audit` ARIA vs `Reason (required for audit)` visible | Match accessible name to visible label exactly. | Accessibility + prose. |
| prose | `Balance after submit` shipped vs `Balance after approval` spine | Use **Balance after approval**. | Matches pending semantics. |
| prose | `LKR 25,000.00` vs `50,000 LKR` vs `Rs.` | One canonical LKR rendering; `Money.format(customSymbol:'LKR')` or `includeSymbol:false` + LKR. | Consistent money formatting. |
| prose | `current shipped immediate-apply screen` + `Story 5.6 owner-approval wording` + `any active user` | Keep factual conflict note; remove `[NOTE FOR UX]` only after correct-course. | No silent conflict. |

## Summary
- Total recommendations: **13**.
- Estimated reduction if all structure edits accepted: **~400+ words** on top of existing duplication; no comprehension loss.
- No length target provided.
- Comprehension trade-offs: condensing duplicate Propose adjustment rules reduces redundancy but requires clear cross-references.
