# Phase 4, step 4.1: placebo in time

Script: `R/phase4_robustness/21_placebo_time.R`. Rule: `docs/pre_registered_choices.md`, section 9, written and
committed before estimating the placebo. Output: `output/phase4_robustness/placebo_time_{summary,monthly}.csv`,
`checks_21_placebo_time.txt`.

## What is done

We pretend that the euro arrives in **January 2017**. The pre-period runs from January 2005 to December 2016 (144 months), the fictitious
post-period from January 2017 to December 2019 (36 months), and no data after December 2019 is used. The data are
treated as at the December 2016 origin of the CV. `TOTAL` only, std version. Methods and inference are
those of Phase 3; for the FarmTreat cumulative effect there are 109 blocks (144 − 36 + 1). Bai and Ng stays
descriptive only, because ρ₂ at the December 2016 origin is 0.683 < 0.71 (rule of section 2).

## Checks

| Check | Outcome |
|---|---|
| FarmTreat forecasts and Bai and Wang pre counterfactual = CV at the December 2016 origin | OK (difference ≤ 1·10⁻¹⁴) |
| "Actual" Croatia of the fictitious post = "actual" of the CV | OK (identical) |
| No data after December 2019 (180 rows) | OK |
| 109 blocks × 36 months; 60 CV errors per method (without the December 2016 origin); ρ₂ = 0.683 | OK |

The FarmTreat lasso on the fictitious pre-period selects one series (`ES_CP073`).

## Results (placebo; the same quantity on the actual post-period alongside)

| Method | Quantity | Placebo | Inference | No effect found | Actual estimate (Phase 3) |
|---|---|---|---|---|---|
| FarmTreat | impact in January 2017 | −0.433 | t = −1.85; p = 0.098 | yes | 0.413 |
| Bai and Wang | impact in January 2017 | 0.073 | t = 0.31; p = 0.754 | yes | −0.409 |
| OLS benchmark | impact in January 2017 | −0.141 | t = −0.53; p = 0.623 | yes | −0.218 |
| FarmTreat | cumulative at December 2017 | 0.003 | band [−1.69; 1.70]; p = 1.000 | yes | 2.170 |
| FarmTreat | cumulative at December 2019 | −0.193 | band [−1.92; 2.60]; p = 0.882 | yes | 7.948 |
| FarmTreat | average effect, 36 months | −0.005 | band [−0.053; 0.072]; p = 0.882 | yes | 0.221 |
| Bai and Wang | average effect, 36 months | 0.099 | CI [0.031; 0.167]; p = 0.004 | **no** | 0.113 |
| Bai and Ng (re-estimated) | average effect, 36 months | 0.099 | descriptive | — | 0.113 |
| Bai and Ng (re-estimated) | impact in January 2017 | 0.067 | descriptive | — | −0.416 |

Impact and cumulative effects are in points on the price level; the average effect is in points per month.

- **FarmTreat:** no effect found on any quantity. The cumulative effect stays close to zero for all 36
  months (−0.19 at December 2019).
- **Bai and Wang:** finds a significant average effect in the period without the euro (0.099 per month, p = 0.004),
  of a size similar to the actual one (0.113). Bai and Ng, descriptive, gives the same value (0.099). Under the
  rule of section 9 this result is reported next to the actual average effect of Bai and Wang and Bai and Ng; it
  changes no estimate or choice of Phase 3.
- **Impact in January 2017:** no method finds a significant effect. The caveat of section 9
  about the VAT on restaurants in January 2017 applies.
