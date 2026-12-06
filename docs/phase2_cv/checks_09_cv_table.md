# Final CV table (`09_cv_table.R`, Phase 2, step 2.4) — 25 October 2026, k updated with step 2.5

Script: [`R/phase2_cv/09_cv_table.R`](../../R/phase2_cv/09_cv_table.R). Input: `output/phase2_cv/cv_errors.csv`
(script 08, already with Bai and Ng) and `output/phase2_cv/choose_k.csv` (script 10, k of PCR and FarmTreat). Output in
`output/phase2_cv/tables/`:

| File | Content |
|---|---|
| `cv_table.csv` | the cells as in the table, one row per sample × series × method |
| `cv_table_numbers.csv` | the numbers at full precision: `k`, `n_origins`, `rmse`, `rmse_rel`, `mean_error` |
| `cv_table_TOTAL.tex`, `cv_table_CP111.tex` | LaTeX tables, all origins |
| `cv_table_TOTAL_to_jun2018.tex`, `cv_table_CP111_to_jun2018.tex` | LaTeX tables, origins up to June 2018 |

The `.tex` files use `booktabs` and `float` (`[H]`), like the design document: they can be included with
`\input{...}` or pasted. Compiled with the design document's preamble: no errors and no overfull
lines.

| # | Check | Outcome |
|---|---|---|
| 1 | All origins: RMSE and relative RMSE equal to `cv_rmse.csv` (script 08) | **OK** |
| 2 | Origins used: `TOTAL` 61 (43 up to June 2018); `CP111` 60 / 49 / 36 (42 / 31 / 18) | **OK** |
| 3 | Benchmark equal in the two versions | **OK** |

**Format** (Table 24 of design document v2.14, `tab:cvschema`): RMSE on the price level for the
benchmark (percentage points), RMSE relative to the benchmark for the other methods (below 1 the method
beats it). In brackets the mean error on the level, observed minus forecast: positive means that the
method underestimates prices. Bai and Wang pre and Bai and Ng on the divisions with k = 2; PCR and FarmTreat on the groups
with the k chosen by the CV (step 2.5, script 10): **k = 14 in the std version, k = 21 in nostd**. PCR and FarmTreat are on two rows: the
design document's layout puts them together, but here one can see that they almost always coincide to the second digit.
`CP111` without the windows containing January 2017.

## `TOTAL`, all origins (61)

| Method | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| OLS benchmark (RMSE) | 0.26 (+0.06) | 0.92 (+0.70) | 3.93 (+3.43) | (same) | | |
| Bai and Wang pre | 0.88 (+0.08) | 1.16 (+0.87) | 1.04 (+3.81) | 0.99 (+0.07) | 1.21 (+0.53) | 1.49 (+4.55) |
| PCR, CV k | 0.91 (+0.00) | **0.45** (−0.05) | **0.23** (+0.23) | 0.93 (+0.06) | 0.89 (+0.62) | 1.02 (+3.41) |
| FarmTreat, CV k | 0.91 (+0.00) | **0.45** (−0.05) | **0.23** (+0.24) | 0.93 (+0.06) | 0.89 (+0.62) | 1.02 (+3.41) |
| Bai and Ng tall-wide | 0.88 (+0.08) | 1.15 (+0.84) | 1.11 (+3.98) | 1.03 (+0.06) | 1.21 (+0.51) | 1.48 (+4.47) |
| Bai and Ng with re-estimation | 0.88 (+0.08) | 1.16 (+0.87) | 1.08 (+3.93) | 1.00 (+0.07) | 1.21 (+0.53) | 1.49 (+4.53) |

## `CP111`, all origins (60 / 49 / 36)

| Method | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| OLS benchmark (RMSE) | 0.37 (+0.01) | 1.19 (−0.20) | 2.15 (+0.18) | (same) | | |
| Bai and Wang pre | 0.92 (+0.08) | 0.97 (+0.51) | 1.82 (+3.23) | 0.91 (+0.07) | 0.98 (+0.39) | 2.95 (+4.50) |
| PCR, CV k | 0.91 (+0.08) | 1.04 (+0.55) | 1.26 (+1.62) | 0.92 (+0.09) | 0.98 (+0.63) | 2.06 (+3.72) |
| FarmTreat, CV k | 0.91 (+0.08) | 1.03 (+0.51) | 1.25 (+1.58) | 0.92 (+0.09) | 0.98 (+0.64) | 2.06 (+3.72) |
| Bai and Ng tall-wide | 0.92 (+0.08) | 0.96 (+0.53) | 2.72 (+4.31) | 0.91 (+0.07) | 0.98 (+0.38) | 2.95 (+4.48) |
| Bai and Ng with re-estimation | 0.92 (+0.08) | 0.98 (+0.52) | 2.49 (+4.07) | 0.91 (+0.07) | 0.98 (+0.38) | 2.95 (+4.49) |

## Only the origins up to June 2018

Before the tall block of Bai and Ng contains the 2021–2022 inflation (report of script 07, section
Bai and Ng).

`TOTAL` (43 origins):

| Method | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| OLS benchmark (RMSE) | 0.28 (+0.09) | 1.07 (+0.91) | 3.00 (+2.84) | (same) | | |
| Bai and Wang pre | 0.85 (+0.10) | 1.15 (+1.09) | **1.20** (+3.46) | 0.92 (+0.08) | 1.15 (+0.86) | 1.08 (+2.97) |
| PCR, CV k | 0.85 (+0.02) | 0.32 (+0.04) | 0.26 (+0.15) | 0.84 (+0.06) | 0.78 (+0.58) | 0.86 (+2.45) |
| FarmTreat, CV k | 0.85 (+0.02) | 0.31 (+0.05) | 0.25 (+0.17) | 0.84 (+0.06) | 0.78 (+0.58) | 0.86 (+2.45) |
| Bai and Ng tall-wide | 0.84 (+0.10) | 1.14 (+1.09) | **1.20** (+3.46) | 0.96 (+0.07) | 1.16 (+0.82) | 1.05 (+2.87) |
| Bai and Ng with re-estimation | 0.84 (+0.11) | 1.15 (+1.10) | **1.21** (+3.49) | 0.93 (+0.08) | 1.15 (+0.85) | 1.07 (+2.95) |

`CP111` (42 / 31 / 18 origins):

| Method | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| OLS benchmark (RMSE) | 0.37 (+0.02) | 1.07 (+0.26) | 1.86 (+0.30) | (same) | | |
| Bai and Wang pre | 0.96 (+0.07) | 1.17 (+0.78) | **1.70** (+2.69) | 0.96 (+0.06) | 1.18 (+0.62) | 1.61 (+2.41) |
| PCR, CV k | 0.96 (+0.10) | 1.25 (+1.03) | 1.82 (+2.96) | 0.90 (+0.07) | 1.22 (+0.73) | 1.92 (+3.15) |
| FarmTreat, CV k | 0.97 (+0.10) | 1.23 (+0.97) | 1.80 (+2.89) | 0.90 (+0.07) | 1.22 (+0.74) | 1.92 (+3.15) |
| Bai and Ng tall-wide | 0.96 (+0.07) | 1.16 (+0.80) | **1.71** (+2.68) | 0.96 (+0.06) | 1.18 (+0.61) | 1.60 (+2.38) |
| Bai and Ng with re-estimation | 0.96 (+0.08) | 1.17 (+0.80) | **1.72** (+2.74) | 0.96 (+0.06) | 1.18 (+0.61) | 1.61 (+2.39) |

## What the tables say

Caveat from the design document: the 61 origins are not 61 independent pieces of information (at h = 36 they cover
fewer than three non-overlapping periods). Small differences, such as a relative RMSE of 0.97, should not be
read as wins.

1. **Does high dimension beat the benchmark?** For `TOTAL`, std version, yes, and clearly so with the groups:
   PCR and FarmTreat with k = 14 err less than half as much as the benchmark at 12 months (0.45) and less than a
   quarter at 36 (0.23), and are almost unbiased (mean error +0.23 points at 36 months against +3.43).
   With 2 factors on the divisions (Bai and Wang, Bai and Ng) no: all methods beat the benchmark slightly at
   1 month (0.88–0.91), but Bai and Wang and Bai and Ng lose to it at 12 and 36 months (1.04–1.16). For `CP111` at
   36 months no method beats the benchmark (PCR 1.26; Bai and Wang 1.82); at 12 months Bai and Wang and Bai and Ng
   are at 0.96–0.97, i.e. on a par. The `CP111` benchmark is the only almost unbiased method
   (+0.18); the others underestimate restaurant and café prices by 1.6–4.3 points at 36 months.
2. **Is Bai and Ng close to Bai and Wang?** Yes, in the origins up to June 2018 they coincide (at 36 months, std:
   `TOTAL` 1.20 and 1.20; `CP111` 1.70 and 1.71). On all origins Bai and Ng departs at 36 months in the
   std version (`TOTAL` 1.11 against 1.04; `CP111` 2.72 against 1.82), because of the second 2021–2022 factor
   that does not exist in the wide block. At 1 and 12 months and in the nostd version they are always on a par.
3. **Does re-estimation help?** Only where there is something to correct: on all origins, std, at 36 months
   (`TOTAL` from 1.11 to 1.08; `CP111` from 2.72 to 2.49), recovering about a quarter of the distance from Bai and
   Wang. In the origins up to June 2018 and in the nostd version nothing changes (differences ≤ 0.03).
4. **What changes without standardisation?** For `TOTAL` almost all the advantage of the groups is lost:
   PCR, each version with its own k (14 in std, 21 in nostd), goes from 0.45 to 0.89 at 12 months and from 0.23 to 1.02
   at 36, with a bias of +3.41 points.
   Bai and Wang and Bai and Ng also get worse at 36 months (1.48–1.49 against 1.04–1.11). For `CP111` at 36 months
   all methods are much worse than the benchmark (2.1–3.0). At 1 and 12 months the two versions are similar.
   This is consistent with the Phase 1 diagnostics: without standardisation, with few factors the pre R² of `TOTAL`
   is about 0 (`docs/phase1_data/data_checks.md`). With its own k (21, after extending the grid to
   40) the nostd version improves a bit relative to k = 14 (`TOTAL` at 12 months 0.89 against 0.94), but stays
   far from the std one. Details of the choice in `docs/phase2_cv/checks_10_choose_k.md`.
