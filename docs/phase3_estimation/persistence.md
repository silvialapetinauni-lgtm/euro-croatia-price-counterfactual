# Phase 3, step 3.6: step or ramp?

Script: `python/phase3_estimation/20_persistence.py`. Output: `output/phase3_estimation/figures/persistence_TOTAL.png`,
`output/phase3_estimation/persistence_summary.csv`. References: design document, section "Persistence: step or
ramp?"; outline, step 3.6. Step 3.7 (pairwise comparisons) was dropped on 7 November 2026: the
comparisons between the methods are written in the conclusions of the paper.

## What is done

A visual comparison and a table, **only with numbers already produced** by steps 3.1–3.4 (scripts 14,
15, 17 and 18). No new estimate and no new test. `TOTAL`, std version.

- **Figure, panel A:** observed Croatian monthly inflation and counterfactuals of FarmTreat, Bai and Ng
  (re-estimated), Bai and Wang (pre counterfactual) and the OLS benchmark, January 2023 – December 2025, in points per
  month.
- **Figure, panel B:** cumulative effect on the price level. FarmTreat has the 95% band from the 181
  blocks. Bai and Ng (θ), Bai and Wang (τ*, systematic effect) and OLS appear only as descriptive lines,
  without bands, because they are not used for the cumulative effect: their minimum detectable effect is 11–12 points.
- **How to read it:** step = jump in January and then a flat cumulative; ramp = cumulative that keeps
  rising.
- **Table:** the three tools of the joint reading in the design document, copied from the existing outputs.

We chose not to add yearly averages: they were not planned and the figure shows the same pattern.

## Checks

- The FarmTreat cumulative recomputed as the sum of the monthly effects matches
  `farmtreat_monthly.csv` (maximum difference 3·10⁻⁶, due to rounding).
- The post-period months are the same for the four methods, and the observed inflation is the same in FarmTreat and
  in Bai and Ng.

## Numbers (`persistence_summary.csv`)

| Tool | Quantity | Unit | Estimate | 95% interval / band | p |
|---|---|---|---|---|---|
| FarmTreat | impact in January 2023 | points on the level | 0.413 | — | 0.113 (CV) |
| FarmTreat | cumulative at December 2023 | points on the level | 2.170 | [0.101; 3.843] | 0.027 (blocks) |
| FarmTreat | cumulative at December 2025 | points on the level | 7.948 | [5.715; 9.376] | 0.005 (blocks, minimum) |
| FarmTreat | average effect (cumulative / 36) | points per month | 0.221 | [0.159; 0.260] | 0.005 (blocks) |
| Bai and Wang | a(1) − a(0) | points per month | 0.157 | [0.044; 0.269] | 0.006 |
| Bai and Wang | average effect over the 36 months | points per month | 0.113 | [−0.009; 0.236] | 0.070 |
| Bai and Ng (re-estimated) | average effect over the 36 months | points per month | 0.113 | [0.021; 0.205] | 0.016 |

In the figure, the descriptive cumulative effect at December 2025 is 4.1 for Bai and Ng, 4.1 for Bai and Wang (τ*) and 4.2
for OLS.

The reading in the paper follows the joint-reading table of the design document, with the caveat on the seasonal
step: a ramp measured here is an acceleration relative to the 2013–2022 Croatian mean, not relative to
zero.

**After Phase 4 (7 November 2026).** The placebos do not allow the ramp pattern to be attributed to the euro:
similar cumulative gaps appear in countries without a currency changeover (`docs/phase4_robustness/placebo_space.md`) and
the Bai and Wang average effect also appears in the 2017 placebo (`docs/phase4_robustness/placebo_time.md`). Joint
reading in the design document, section "Placebos and robustness".
