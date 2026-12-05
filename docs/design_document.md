# Design document: summary of the study design

This is an English summary of the project's internal design document (the "memorandum", versions
v2.4–v2.19, written in Italian during October–November 2026). The full Italian document and its outline
remain in the git history (folder `docs/memorandum/` before the English translation of the repository);
when other documents in this repository cite "design document vX.YY, Sec. N", they refer to the section
numbers of that original document. The final paper in `paper/` is the authoritative account of the methods
and results; this page explains the design choices behind it and where each one is implemented.

## 1. Research question

- **Main question (`TOTAL`).** Did euro adoption in Croatia on 1 January 2023 raise the overall level of
  consumer prices (HICP all-items index) relative to a counterfactual without the euro?
- **Sub-question: persistence.** If there is an effect, is it a one-off jump in the price level in January 2023
  (a "step") or higher inflation that continues through 2024–2025 (a "ramp")?
- **Secondary question (`CP111`, restaurants, cafés and bars).** Is the effect stronger in food and beverage
  serving services, where rounding of prices at the currency changeover is most likely?

`TOTAL` is the question readers care about, but the design can only detect impact effects of about
0.7 points, while official estimates are 0.04–0.18 points: a non-significant result was the most likely
outcome and was planned for. `CP111` is cheap to add and is where a plausible effect can be detected.
The hierarchy (`TOTAL` main, `CP111` secondary) was fixed before any estimate, against multiple testing.

## 2. Framework

For each month t, Y_t(0) and Y_t(1) are Croatian monthly inflation without and with the euro; the effect is
τ_t = Y_t(1) − Y_t(0) for t after December 2022. After January 2023 Y_t(0) is never observed: it is the
counterfactual. Before 2023 it is observed, so the strategy is:

1. on the pre-euro months, learn how Croatian inflation depends on European prices;
2. on the post-euro months, use what was learned to **forecast** Y_t(0);
3. the effect is observed minus counterfactual.

Step 2 is a forecasting problem, and this is where machine learning enters. Bai and Ng (2021) frame it as a
missing-data problem: Croatian no-euro values after 2022 are empty cells of a panel to complete.

**Two separate requirements for a credible estimate.**

- **(a) The method forecasts well.** Measured by a rolling-origin cross-validation on the pre-treatment
  period, with the error measured on the price level, and judged relative to the size of the effect sought.
- **(b) The identifying assumptions hold.** These are common to all methods and are argued, and partly
  checked with placebos:
  - **H1, untreated controls:** prices in other countries were not moved by the Croatian euro (Croatia is a small economy);
  - **H2, stability:** without the euro, the relation between Croatian and European prices would have stayed as estimated before 2023;
  - **H3, no other Croatia-specific shock in January 2023:** without the euro, the Croatia-specific part of prices would have done nothing systematic after December 2022.

No method makes the estimate causal: the assumptions do. Methods are chosen for forecast quality (measured
by the CV) and for their tools to quantify uncertainty.

## 3. Why it is a high-dimensional problem

The predictors are the inflation rates of many price series in 25 other EU countries: 1,113 series at the
ECOICOP group level and 325 at the division level, against 216 pre-period months. With more predictors than
observations OLS is not feasible, and even with fewer it would overfit. The methods therefore summarise the
controls with a small number of common factors (and, in FarmTreat, a lasso on the remaining idiosyncratic
components).

## 4. Data

- **Source:** Eurostat HICP, monthly indices, dataset `prc_hicp_minr` (ECOICOP v2, COICOP 2018, base 2025 = 100),
  January 2005 – December 2025 (252 months). Downloaded with `R/phase1_data/01_download_hicp.R`.
- **Croatian series:** `TOTAL` (all items) and `CP111` (food and beverage serving services).
- **Controls (donor pool):** the 25 other EU countries excluding Croatia and Bulgaria (Bulgaria was preparing
  its own euro adoption). Euro-area aggregates are excluded.
- **Aggregation level (option B, decided 16 October 2026):** groups (1,113 series) for PCR and FarmTreat,
  whose lasso can exploit the correlation between sibling series; divisions (325 series) for Bai and Wang
  and Bai and Ng, which assume weakly correlated idiosyncratic errors.
- **Complete series:** a country × item series is kept only if it is complete over 2005–2025; 49 group
  series are dropped and documented (`data/processed/support/series_dropped.csv`).
- **Transformations** (`docs/phase1_transformation_choices/seasonality_dummy_checks.md`):
  monthly log-differences × 100, deseasonalised by subtracting calendar-month means. Croatian means are
  computed on the pre-period only, in two blocks (2005–2012 and 2013–2022) because Croatian seasonality
  changes after EU entry; control means use the whole sample. January 2017 of `CP111` (catering VAT from 13%
  to 25%) gets an impulse dummy and is excluded from the January mean.
- **Standardisation:** controls standardised to mean 0 and variance 1 (main version) because their variances
  differ by a factor of 270; the non-standardised version is kept as a comparison. Croatian series are never
  standardised, so effects stay in percentage points.

The processed datasets and where each is used are listed in `data/processed/README.md`.

## 5. Samples

- **Pre-period:** January 2005 – December 2022 (216 months), used to estimate every model.
- **Post period:** January 2023 – December 2025 (36 months), used only to compute effects.
- The post-euro period is **not** a test set: forecast quality is measured only on the pre-period, with the
  rolling cross-validation. No Croatian data after December 2022 enter any estimated parameter.

## 6. Factor model

All three main methods are **approximate static factor models**: a few pervasive factors drive European
prices, plus idiosyncratic components that may be weakly correlated. Phase 1b diagnostics
(`docs/phase1_data/factor_diagnostics.md`) show one strong pervasive factor and a few weaker,
interpretable ones in the standardised version, residual block correlation within countries at the group
level, stable loadings at the division level, and a regime of greater commonality from 2022 (Ahn and
Luciani, 2024), which is the main threat to H2.

## 7. Methods

| Method | Panel, k | Role |
|---|---|---|
| **FarmTreat** (Fan, Masini and Medeiros, 2022): PCA factors + lasso (BIC) on the idiosyncratic components of the controls | groups, k = 14 (std) / 21 (nostd), chosen by the CV | main method for the impact test, the monthly path and the cumulative effect |
| **Bai and Wang** (2026): regression of Croatia on the factors, separately before and after the treatment | divisions, k = 2 | average effect over the 36 months, with HAC inference; tests on the intercept change |
| **Bai and Ng** (2021): tall-wide factor imputation, with one re-estimation step | divisions, k = 2 | average effect over the 36 months with an analytic interval, used only if the canonical-correlation rule ρ₂ ≥ 0.71 holds |
| **PCR** (principal component regression) | groups, same k as FarmTreat | FarmTreat without the lasso; comparison |
| **OLS benchmark**: Croatia on the same item (`TOTAL` or `CP111`) in the 25 control countries | low-dimensional (25 regressors) | shows whether high dimension helps |

The effect on the price level from January 2023 to month t is the sum of the monthly effects. Three summary
numbers for `TOTAL`: the **impact** in January 2023 (FarmTreat), the **cumulative effect** at December 2023 and
December 2025 (FarmTreat, with inference from 181 overlapping 36-month blocks of pre-period residuals), and
the **average effect** over the 36 months (Bai and Wang, Bai and Ng). For `CP111` only the impact is tested.

**Persistence (step or ramp).** Read jointly from the monthly path, the cumulative effect at 12 and 36
months and the average effect: a step is a jump in January followed by a flat cumulative; a ramp is a
cumulative that keeps rising (`python/phase3_estimation/20_persistence.py`).

## 8. Rolling-origin cross-validation

- **Why not k-fold:** time series are autocorrelated and the counterfactual is a multi-step forecast.
- **Scheme:** many "fake euro adoptions" in the past. 61 origins (December 2014 – December 2019); at each
  origin every method is estimated on data up to the origin only and forecasts the next 36 months, which
  all fall before January 2023.
- **Metric:** error on the price level (cumulated monthly errors) at horizons h = 1, 12 and 36, matching the
  three summary numbers; RMSE relative to the OLS benchmark.
- **Uses:** choose k for PCR and FarmTreat; compare methods; measure the **minimum detectable effect**
  (2.8 × CV RMSE, 80% power at 5%) before looking at the post period; provide the error distribution for the
  empirical p-values of the impact tests.

Results and the choices fixed from them are in `docs/phase2_cv/` and `docs/pre_registered_choices.md`.

## 9. Pre-registration

All choices that determine the main results (data, transformations, k, methods, tests, reading rules
including the wording for a non-significant result) were written in `docs/pre_registered_choices.md` and
frozen with the git tag `pre-registration-2026-10-28` (commit `075f64f`) before any Phase 3 estimate.
Later additions (FarmTreat block inference, placebos) are dated, and the document says which were written
before and which after seeing estimates.

**Main tests**, on `TOTAL`:

1. **Impact in January 2023** (FarmTreat): t = effect / CV RMSE at h = 1 (threshold 1.96, about 0.47 points)
   and empirical p-value from the 61 CV errors; robustness with the OLS benchmark and Bai and Wang.
2. **Average effect over the 36 months** (Bai and Wang; Bai and Ng if ρ₂ ≥ 0.71).

On `CP111`: a single secondary test at impact, with the same procedure (60 CV errors).

## 10. Placebos and robustness

- **Placebo in time:** fake adoption in January 2017 with 36 post-period months (no data after December 2019).
- **Placebo in space:** each of the 14 pre-2004 EU members in the pool, in turn, treated in January 2023,
  with FarmTreat on `TOTAL`; statistic: post/pre RMSE ratio (Abadie, Diamond and Hainmueller, 2010). The same
  on the normalised impact of `CP111`, as a check of the restaurant result.
- **Robustness (appendix, only sign and order of magnitude read):** k ± 1; Bai and Wang with k = 1 and with an
  intercept shift only; all estimates without standardisation; Bai and Ng without re-estimation and on groups.

## 11. Econometric problems and threats to identification

**Main econometric problems.**

1. Bai and Wang attribute to the euro any change in Croatia after 2023, including changes in loadings due to
   the new European inflation regime. Guarded by the intercept-only version and the comparison with FarmTreat and
   Bai and Ng, which estimate nothing on the post period.
2. The post-period regression of Bai and Wang has only 36 months (3 coefficients with k = 2).
3. Inference from placebos across countries is coarse (minimum p-value 1/15 with 14 placebos): only the
   position of Croatia is read.

**Threats to identification** (they cannot be "controlled for", since they all arrive in January 2023 and only in Croatia):

- **Schengen** entry on the same day: probably small, and mostly affecting tourist flows in summer.
- **Tourism**, a very strong year in 2023: the most serious threat for `CP111`; European tourist demand is in
  the factors (Greek, Italian, Spanish and Portuguese restaurants are in the pool), so only a Croatia-only boom is uncovered.
- **Price caps and fiscal measures** in 2022–2023: they concern food and energy, not restaurants, and push
  against an effect on `TOTAL`. There was no change in catering VAT in January 2023.
- **Timing argument:** rounding at the changeover predicts a jump in January–February 2023; tourism and
  Schengen push prices in summer. A winter jump is hard to explain with tourism.

The estimated effect includes any Croatia-specific shock of January 2023; the euro is the main candidate.

## 12. Results in brief

From `output/phase3_estimation/headline_numbers_summary.csv` and the Phase 4 outputs (see the final paper):

- **`TOTAL`, impact:** FarmTreat +0.41 points, below the significance threshold of 0.47 (empirical p = 0.113):
  no jump is visible, as expected given the minimum detectable effect of 0.7 points.
- **`CP111`, impact:** FarmTreat **+2.82 points** (t = 8.44, p = 1/61, larger than all 60 CV errors), confirmed
  by the OLS benchmark (+2.44) and Bai and Wang (+1.90); Croatia ranks 1st of 15 in the placebo in space.
- **`TOTAL`, cumulative:** FarmTreat 7.95 points at December 2025, but the placebo in space ranks Croatia 11th of 15:
  deviations of this size are common in 2023–2025 for countries without a currency change.
- **`TOTAL`, average effect:** 0.113 points per month (Bai and Wang and Bai and Ng), the same size as their
  average bias in the CV (0.106–0.109) and as the 2017 placebo (0.099): not attributable to the euro.

**Conclusion:** a clear, robust jump in restaurant and café prices at the changeover, and no solid evidence
of a persistent effect of the euro on the overall price level.
