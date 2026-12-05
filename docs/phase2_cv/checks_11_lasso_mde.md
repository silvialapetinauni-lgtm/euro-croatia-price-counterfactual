# FarmTreat lasso and minimum detectable effect (`11_lasso_mde.R`, Phase 2, step 2.6) — 25 October 2026

Script: [`R/phase2_cv/11_lasso_mde.R`](../../R/phase2_cv/11_lasso_mde.R). It uses the k chosen in step 2.5
(script 10): **k = 14 in the std version, k = 21 in nostd**, for PCR and FarmTreat. Input: files of
scripts 07, 08 and 10 in `output/phase2_cv/`. Run order: 07 → 08 → 10 → 09 → 11.

Output in `output/phase2_cv/tables/`:

| File | Content |
|---|---|
| `lasso_summary.csv` | per series × version: origins with at least one selected series, series per origin, FarmTreat − PCR difference (per month and on the level at 12 and 36 months, mean and maximum of the absolute value) |
| `lasso_series.csv` | series selected by the lasso, with readable name and number of origins (out of 61) |
| `mde.csv` | minimum detectable effect per version × series × method × sample (`all`, `to_jun2018`) × h, with `rmse`, `mde` and `mde_per_month` (= `mde` / h) |
| `mde_std.tex`, `mde_nostd.tex` | LaTeX tables in the format of Table 27 of design document v2.14 (std in the text, nostd in the appendix) |
| `lasso_series_std.tex` | selected series, std version |

The `.tex` files compile with the design document's preamble: no errors and no overfull lines
(`lasso_series_std.tex` also uses the `array` package, already loaded by `tabularx`).

| # | Check | Outcome |
|---|---|---|
| 1 | The series frequencies add up to `n_selected` of each origin | **OK** |
| 2 | 72 rows of the minimum detectable effect on all origins; in the subsample 43 origins for `TOTAL`, 42 / 31 / 18 for `CP111` | **OK** |
| 3 | Where the lasso selects nothing, FarmTreat coincides with PCR | **OK** (difference < 10⁻¹⁰) |

**Series names.** Country + ECOICOP v2 group (COICOP 2018, base 2025 = 100, dataset `prc_hicp_minr`):
official English name (checked on 28 October 2026).

## 1. FarmTreat lasso

| Series | Version | k | Origins with at least one series (out of 61) | Series per origin | FarmTreat − PCR, mean per month | On the level, h = 12 (mean / max) | On the level, h = 36 (mean / max) |
|---|---|---|---|---|---|---|---|
| `TOTAL` | std | 14 | **20 (33%)** | 1–3 | **0.008** | 0.01 / 0.20 | 0.04 / 0.35 |
| `TOTAL` | nostd | 21 | 0 | — | 0 | 0 / 0 | 0 / 0 |
| `CP111` | std | 14 | **20 (33%)** | **1–7** | 0.008 | 0.03 / 0.23 | 0.05 / 0.23 |
| `CP111` | nostd | 21 | 9 (15%) | 2 | 0.002 | 0.01 / 0.12 | 0.03 / 0.26 |

Percentage points, absolute value; means over all 61 origins (including those where the lasso
selects nothing, where the difference is 0). In the origins with a selection only, the mean difference per month is
0.024 for `TOTAL` and 0.025 for `CP111` (std).

Selected series, std version:

| Croatian series | Selected series | Origins (out of 61) |
|---|---|---|
| `TOTAL` | `ES_CP073` Spain, Passenger transport services | 19 |
| | `DE_CP074` Germany, Transport services of goods | 3 |
| | `CY_CP072` Cyprus, Operation of personal transport equipment | 2 |
| `CP111` | `EL_CP097` Greece, Newspapers, books and stationery | 17 |
| | `BE_CP055` Belgium, Tools and equipment for house and garden | 14 |
| | `EL_CP074` Greece, Transport services of goods | 14 |
| | `HU_CP096` Hungary, Cultural services | 12 |
| | `SK_CP071` Slovakia, Purchase of vehicles | 10 |
| | `LT_CP101` Lithuania, Early childhood and primary education | 7 |
| | `HU_CP023` Hungary, Tobacco | 6 |
| | `EL_CP133` Greece, Social protection | 4 |

nostd version, `CP111`: `LV_CP074` Latvia, Transport services of goods, and
`LV_CP139` Latvia, Other services, together, in 9 origins.

**Reading.** As expected from the report of script 07: for `TOTAL` (std) the lasso almost always selects
`ES_CP073`, in 20 origins out of 61, and moves the forecast by less than 0.01 points per month. For `CP111` it selects
1–7 series in 33% of the origins. The series chosen for `CP111` have no evident economic link with
restaurants and bars, and change from one origin to the next: the lasso picks up sample correlations, not a
mechanism. **The FarmTreat counterfactual is in practice the PCR one**, for both series and both
versions (at most 0.35 points on the level at 36 months, in a single origin).

## 2. Minimum detectable effect

**Minimum detectable effect = 2.8 × CV RMSE** (80% power, two-sided 5% test: 1.96 + 0.84),
in percentage points on the price level. h = 1 is the impact (January 2023), h = 12 the cumulative effect at
December 2023, h = 36 at December 2025. Computed only from the CV errors, i.e. on pre-euro data:
no Croatian data after 2022 enter this table, which stays fixed before the estimates.

Bai and Ng in two ways, side by side, without choosing: **(a)** RMSE on all 61 origins; **(b)** RMSE on
the origins up to June 2018 only, where the factors of the tall and wide blocks coincide (report of
script 07, Bai and Ng section).

### std version (text)

| Series | Specification | Impact (h = 1) | Dec 2023 (h = 12) | Dec 2025 (h = 36) |
|---|---|---|---|---|
| `TOTAL` | OLS benchmark | 0.7 | 2.6 | 11.0 |
| | **FarmTreat, groups, k = 14** | **0.7** | **1.2** | **2.5** |
| | PCR, groups, k = 14 | 0.7 | 1.2 | 2.5 |
| | Bai and Wang pre, divisions, k = 2 | 0.6 | 3.0 | 11.4 |
| | Bai and Ng tall-wide (a) | 0.7 | 3.0 | 12.2 |
| | Bai and Ng tall-wide (b) | 0.7 | 3.4 | 10.0 |
| | Bai and Ng with re-estimation (a) | 0.6 | 3.0 | 11.9 |
| | Bai and Ng with re-estimation (b) | 0.7 | 3.4 | 10.1 |
| `CP111` | OLS benchmark | 1.0 | 3.3 | **6.0** |
| | FarmTreat, groups, k = 14 | 0.9 | 3.4 | 7.5 |
| | PCR, groups, k = 14 | 0.9 | 3.5 | 7.6 |
| | Bai and Wang pre, divisions, k = 2 | 0.9 | 3.2 | 10.9 |
| | Bai and Ng tall-wide (a) | 0.9 | 3.2 | 16.3 |
| | Bai and Ng tall-wide (b) | 1.0 | 3.5 | 8.9 |
| | Bai and Ng with re-estimation (a) | 0.9 | 3.3 | 15.0 |
| | Bai and Ng with re-estimation (b) | 1.0 | 3.5 | 9.0 |
| Reference | Eurostat, `TOTAL` | 0.04–0.18 | ECB: ≲ 0.4 on annual inflation | |

- For `TOTAL` the numbers of FarmTreat/PCR (0.7 / 1.2 / 2.5) and of Bai and Wang (0.6 / 3.0 / 11.4) are those
  of Table 27 of design document v2.14. For `CP111` they change, because Table 27 still used the
  v2.8 seasonality: FarmTreat/PCR 0.9 / 3.4–3.5 / 7.5–7.6 (before 0.9 / 2.9 / 5.7), Bai and Wang
  0.9 / 3.2 / 10.9 (before 0.9 / 3.1 / 6.4). **Table 27 must be updated** for `CP111` and for Bai and Ng,
  which there provisionally used the PCR RMSE.
- **Bai and Ng (a) and (b).** (b) is lower at 36 months (`TOTAL` 10.0 against 12.2; `CP111` 8.9 against 16.3)
  but higher at 12 months (`TOTAL` 3.4 against 3.0). The subsample does not only change the factor problem:
  it also changes the period (the `TOTAL` benchmark also goes from 2.6 to 3.0 at 12 months). The clean comparison
  is with Bai and Wang on the same subsample, and there they coincide: `TOTAL` 3.4 and 10.1 for Bai and Wang,
  3.4 and 10.0 for Bai and Ng (`mde.csv`).
- For `CP111` at 36 months the lowest minimum detectable effect is the benchmark's (6.0).

### nostd version (appendix)

| Series | Specification | Impact (h = 1) | Dec 2023 (h = 12) | Dec 2025 (h = 36) |
|---|---|---|---|---|
| `TOTAL` | OLS benchmark | 0.7 | 2.6 | 11.0 |
| | FarmTreat / PCR, groups, k = 21 | 0.7 | 2.3 | 11.2 |
| | Bai and Wang pre, divisions, k = 2 | 0.7 | 3.1 | 16.4 |
| | Bai and Ng tall-wide (a) / (b) | 0.8 / 0.8 | 3.1 / 3.5 | 16.3 / 8.8 |
| | Bai and Ng with re-estimation (a) / (b) | 0.7 / 0.7 | 3.1 / 3.4 | 16.4 / 9.0 |
| `CP111` | OLS benchmark | 1.0 | 3.3 | 6.0 |
| | FarmTreat / PCR, groups, k = 21 | 0.9 | 3.3 | 12.4 |
| | Bai and Wang pre, divisions, k = 2 | 0.9 | 3.3 | 17.8 |
| | Bai and Ng tall-wide (a) / (b) | 0.9 / 1.0 | 3.3 / 3.5 | 17.7 / 8.3 |
| | Bai and Ng with re-estimation (a) / (b) | 0.9 / 1.0 | 3.3 / 3.5 | 17.8 / 8.4 |

At impact the two versions are equal; at 12 and 36 months the nostd version sees much less (for `TOTAL`
FarmTreat 2.3 and 11.2 against 1.2 and 2.5).

## 3. What we will be able to say about the euro effect

Main specification for `TOTAL`: FarmTreat, groups, k = 14, std version (main test
at impact, design document v2.12). "Minimum detectable effect" means: an effect of this size
would be found significant 8 times out of 10; a smaller one probably not.

**`TOTAL`, impact in January 2023: 0.7 points.** Eurostat's estimates are 0.04–0.18 points, i.e. 4 to 17
times smaller. An effect of that size cannot be told apart from the monthly noise of Croatian
inflation. The most likely result is "not significant", and the right sentence is the one in the design document
(section "Croatian outcomes"): our interval contains Eurostat's estimates and rules out large jumps. With
an estimate close to zero, the 95% interval would be about ± 0.5 points (1.96 × RMSE = 0.47). We will not be able to say "the euro had no effect".

**`TOTAL`, cumulative at December 2023: 1.2 points on the level.** The ECB speaks of at most about 0.4 points
on annual inflation, i.e. at most about 0.4 points on the level after one year: 3 times below the threshold.
With an estimate close to zero we will be able to rule out that the euro raised the price level by more than about
0.8 points in the first year (1.96 × RMSE = 0.81), not to confirm an effect of the size estimated by the ECB and Eurostat. With Bai and Wang or Bai and Ng (3.0 points) one
sees much less.

**`TOTAL`, cumulative at December 2025: 2.5 points on the level** (on average about 0.07 points per month). Even a
persistent effect of Eurostat's size would stay below the threshold. With Bai and Wang and Bai and Ng
(10–12 points) the three-year cumulative is almost useless as a test: their role is the average effect with
its interval, not the cumulative.

**`CP111` (Food and beverage serving services: restaurants, bars, cafés and canteens).**
- At impact the minimum detectable effect is about **0.9–1.0 points in a single month**. If menu price rounding
  produced a jump of a few points in January 2023, the test sees it. It is the only
  case where a plausible effect can exceed the threshold. How large the restaurant jumps were
  in previous changeovers is still to be checked (design document, section "Croatian outcomes"): it is the number needed to say
  whether the power is enough.
- On the cumulative a large effect is needed: 3.2–3.5 points after one year, and at three years 6 points with the benchmark,
  7.5 with FarmTreat, 11 with Bai and Wang.
- For `CP111` we have no official reference in the table: the Eurostat row is for `TOTAL` only.

**In short.** On `TOTAL` we can rule out large effects but not see effects of the size
estimated by Eurostat: a null result is the most likely and is informative if presented that way. On `CP111`
we can see a jump of about one point or more in January 2023, not small or gradual effects.
