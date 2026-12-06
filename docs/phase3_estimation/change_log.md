# Phase 3 — Change log

Bug fixes made during Phase 3, after the choices were frozen (tag
`pre-registration-2026-10-28`). Each entry says what changed, why, in which PR, and whether the fix was
made before or after seeing the estimates it affects. The choices in `docs/pre_registered_choices.md` are not changed
here.

| Date | Script | What changed | Why | PR | Before or after seeing the estimates |
|---|---|---|---|---|---|
| 6 November 2026 | `15_bai_ng.R` | Removed two extra brackets (check D and summary table) | Syntax error (two brackets), fixed before any estimate was printed or saved; the first run had stopped after checks A–C. The counterfactuals were already computed in memory (checks B and C need them), but not shown; the average effect had not been computed yet | #29 | before |
