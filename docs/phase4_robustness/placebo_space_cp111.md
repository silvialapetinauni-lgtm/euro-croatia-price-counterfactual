# Phase 4, step 4.2b: placebo in space on the `CP111` impact (used as a check)

Script: `R/phase4_robustness/23_placebo_space_cp111.R`. Rule: `docs/pre_registered_choices.md`, section 11, written and
committed before estimating it.

**Status: used in the paper since 9 November 2026** (group decision), in the placebo section (Section 6.3 and Figure 5
of the final paper), **as a check of the `CP111` result, not as a
test**. The paper discloses that the decision to run it came after seeing the `TOTAL` results and
the decision to use it after seeing its result. It does not change the test on the `CP111` impact (section 4 of
`pre_registered_choices.md`).

## What is done

The design is that of the placebo on `TOTAL` (section 10), but on the restaurants and cafés series:
- **fictitious treated countries:** the same 14 EU countries from before 2004;
- **controls:** the same, i.e. the panel of the actual estimate without the country's series, with Croatia never among
  the controls;
- **method:** FarmTreat, k = 14, std version;
- **treated series:** the country's `CP111`, deseasonalised with one set of pre-period means and without an impulse;
- **statistic read:** |impact in January 2023| / pre RMSE, like a t with the in-sample error;
- **reading:** rank of Croatia among the 15 cases.

## Checks

- Croatian impact redone equal to Phase 3 (difference 3·10⁻⁷).
- Country series removed from the controls.
- Correct deseasonalisation.

## Result

| Rank | Unit | Impact Jan 2023 | Pre RMSE | \|impact\| / pre RMSE |
|---|---|---|---|---|
| **1** | **HR (Croatia)** | **2.82** | 0.264 | **10.70** |
| 2 | LU | 2.12 | 0.251 | 8.44 |
| 3 | ES | 0.31 | 0.082 | 3.82 |
| 4 | SE | 0.88 | 0.235 | 3.76 |
| 5 | BE | 0.38 | 0.133 | 2.88 |
| 6–15 | EL, PT, DK, IE, NL, DE, AT, FR, IT, FI | from −0.58 to 0.88 | | from 2.48 to 0.03 |

**Croatia ranks 1st of 15**, so p = 1/15 ≈ 0.067, the minimum possible with 15 cases. The only country close to it is
Luxembourg (2.12 points). Full table in `output/phase4_robustness/placebo_space_cp111_summary.csv`.
