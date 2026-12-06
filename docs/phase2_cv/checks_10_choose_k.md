# Choice of k for PCR and FarmTreat (`10_choose_k.R`, Phase 2, step 2.5) — 25 October 2026

Script: [`R/phase2_cv/10_choose_k.R`](../../R/phase2_cv/10_choose_k.R). Input: `output/phase2_cv/cv_rmse.csv`
(script 08). Output: `output/phase2_cv/choose_k.csv` and `output/phase2_cv/figures/choose_k_TOTAL.png`.
Run order: 07 → 08 → **10** → 09 (the table of script 09 reads the chosen k).

**Rule** (design document v2.12, approved): k = the one with the lowest RMSE on the level for
`TOTAL` at h = 12, chosen separately in the std and in the nostd version with the same rule. `CP111` uses
the same k and does not enter the choice. If PCR and FarmTreat gave different k the script would not choose
(group decision): this does not happen.

## Result

| Version | Chosen k (PCR) | Chosen k (FarmTreat) | `TOTAL` RMSE, h = 12 | Relative RMSE, h = 1 / 12 / 36 |
|---|---|---|---|---|
| std (main) | **14** | **14** | 0.414 (PCR), 0.411 (FarmTreat) | 0.91 / 0.45 / 0.23 |
| nostd (comparison) | **21** | **21** | 0.817 | 0.93 / 0.89 / 1.02 |

PCR and FarmTreat choose the same k in both versions: the FarmTreat lasso changes the
forecast very little, so the two curves almost overlap.

![TOTAL RMSE as k varies](../../output/phase2_cv/figures/choose_k_TOTAL.png)

## Std version: the minimum stays at k = 14

It is the same k as in v2.8. The curve, however, is **not flat** near the minimum: k = 14 is a narrow minimum.

| k | 13 | **14** | 15 | 16 | 17 | 20 | 21 |
|---|---|---|---|---|---|---|---|
| `TOTAL` RMSE, h = 12 (PCR) | 0.495 | **0.414** | 0.443 | 0.461 | 0.429 | 0.489 | 0.487 |
| Distance from the minimum | +20% | 0 | +7% | +11% | +4% | +18% | +18% |

- Only k = 14 and k = 17 are within 5% of the minimum.
- The whole range between k = 14 and 22 stays much better than the benchmark anyway (relative RMSE between 0.45 and
  0.54 at 12 months). The conclusion "with the groups PCR clearly beats the benchmark" does not depend on k = 14.
- At h = 36 the minimum is still at k = 14; at h = 1 it is at k = 9 (but at 1 month the differences between k are small:
  0.23–0.24 between k = 5 and 14).
- With 61 overlapping origins, part of the difference between k = 14 and its neighbours is luck: the value k = 14
  should be read as "a good dozen factors", not as an exact number.

## Nostd version: grid extended, the minimum is k = 21

With the grid up to 20 the minimum was on the edge (k = 20). I raised `cv_k_max` from 20 to **40** in
`R/config.R`. Reason: in the shortest estimation window (120 months) the Croatian regression with k factors has
k + 1 parameters (k + 2 for `CP111` with the impulse); 40 = 120 / 3 leaves about 3 months per parameter. Beyond that,
the regression would be almost saturated and would fit the noise. The PCA of the controls uses at least 156 months
(120 + 36), so 40 components can be computed without problems.

- The minimum is at **k = 21**, just beyond the old edge and far from the new one (40). The curve rises after
  k = 26 (0.88–0.98 between k = 30 and 40).
- The edge was not hiding much: k = 21 is better than k = 20 by only 0.3%. **The curve is flat**: all
  k between 10 and 26 (except 14) are within 5% of the minimum (0.82–0.86).
- At h = 36 the nostd minimum is at k = 24; at h = 1 at k = 13.

## The forecasts already computed do not change

Extending the grid only adds rows (k = 21..40 for PCR and FarmTreat): `cv_forecasts.csv.gz` goes
from 386,496 to 737,856 rows. Check 6 of script 07: **maximum difference 0** on all 386,496 rows
already present (k = 1..20 of PCR and FarmTreat and all other methods), both in `forecast` and in `actual`, in the
run that extended the grid (in later runs the check compares with the previous run:
after compressing the csv, 737,856 identical rows). The
lasso for k ≤ 20 is identical too. Script 08 now computes the expected number of rows from `cv_k_max`, instead of
having it written by hand.

## Robustness (chosen k − 1 and + 1)

RMSE relative to the benchmark, h = 1 / 12 / 36 (`CP111` without the windows containing January 2017).

| Version | Method | k | `TOTAL` | `CP111` |
|---|---|---|---|---|
| std | FarmTreat | 13 | 0.88 / 0.53 / 0.27 | 0.91 / 1.04 / 1.29 |
| std | FarmTreat | **14** | 0.91 / 0.45 / 0.23 | 0.91 / 1.03 / 1.25 |
| std | FarmTreat | 15 | 0.92 / 0.48 / 0.25 | 0.92 / 1.00 / 1.26 |
| std | PCR | 13 | 0.89 / 0.54 / 0.27 | 0.90 / 1.05 / 1.30 |
| std | PCR | **14** | 0.91 / 0.45 / 0.23 | 0.91 / 1.04 / 1.26 |
| std | PCR | 15 | 0.93 / 0.48 / 0.25 | 0.91 / 1.02 / 1.27 |
| nostd | FarmTreat | 20 | 0.93 / 0.89 / 1.05 | 0.91 / 0.99 / 2.10 |
| nostd | FarmTreat | **21** | 0.93 / 0.89 / 1.02 | 0.92 / 0.98 / 2.06 |
| nostd | FarmTreat | 22 | 0.92 / 0.89 / 1.00 | 0.90 / 0.99 / 2.06 |

The planned robustness checks (FarmTreat with k = 13 and 15) do not change the conclusions: for `TOTAL` FarmTreat clearly
beats the benchmark at 12 and 36 months with all three k (RMSE on the level at 12 months 0.49 / 0.41 / 0.44);
for `CP111` at 36 months it does not beat it with any of the three (1.25–1.29). All values, for every k from 1 to 40,
are in `choose_k.csv`.

## Format of `output/phase2_cv/choose_k.csv`

One row per version × method (PCR, FarmTreat) × k (1..40), 160 rows: `role` (`chosen`, `robustness`
for chosen k ± 1, empty otherwise), `k_chosen` (empty if PCR and FarmTreat disagree), `k_min`
(the minimum of that method), `distance_from_min_pct` (`TOTAL` RMSE at h = 12 relative to the minimum, in %),
`rmse_TOTAL_h1/h12/h36`, `rel_TOTAL_h1/h12/h36` (relative to the benchmark), `rmse_CP111_h1/h12/h36`.
