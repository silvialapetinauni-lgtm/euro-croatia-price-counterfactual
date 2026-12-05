# Cross-validation choices (Phase 2, step 2.7)

**Date:** 28 October 2026
**Status: approved by the group on 28 October 2026, before looking at any Phase 3 estimate.**
(Draft of 25 October, PR #19.) It takes over Table 28 of design document v2.14 (choices approved with
v2.12 and v2.13), updated with the Phase 2 results and with the decisions of 28 October: seasonality
of `CP111` (section 3), rule for Bai and Ng in Phase 3 (section 2), new role of `CP111` (section 4).
These choices are frozen by the git tag `pre-registration-2026-10-28` on commit `075f64f`.

**Update of 28 October 2026** (after the merge of PR #19): Bai and Ng with k = 1 removed from the rule
of section 2 (rationale: "No method from which a result is read in the text, nor a substitute for it, is used in Phase 3 without having been evaluated in the CV. Robustness checks in the appendix do not require the CV: they serve to check whether sign and order of magnitude change with a choice, and neither their significance nor their minimum detectable effect is interpreted.");
no Diebold–Mariano tests: methods are compared only by their CV RMSE.

**Update of 28 October 2026** (group decision, before looking at any Phase 3 estimate):
the impact of `TOTAL` is tested exactly like that of `CP111`, for consistency (section 5).

**Update of 28 October 2026** (group decision, before looking at any Phase 3 estimate):
inference choices for Bai and Wang (section 6).

References: scripts in `R/phase2_cv/` (07–12), reports in `docs/phase2_cv/`, tables in
`output/phase2_cv/tables/`. Numbers on the price level, in percentage points; standardised version
unless stated otherwise.

## 1. Choices

Status: **unchanged** = as in Table 28; **updated** = same choice, with the Phase 2 numbers;
**new** = arising in Phase 2; **decided 28/10** = decided by the group on 28 October 2026.

### Data and transformations

| Choice | Reason | Status | Where |
|---|---|---|---|
| Croatian seasonality of `TOTAL` with two blocks (2005–12, 2013–22) | F test (6.07 net of the factors, maximum in 2013) and CV; EU entry in 2013 | unchanged | design document, Sec. "Transformations and seasonality" |
| **Seasonality of `CP111` with two blocks (option A)**, no step | we stay consistent with `TOTAL` and with the rule approved in v2.12 ("no choice made by looking at `CP111`") | **decided 28/10** | section 3 |
| January 2017 of `CP111` (catering VAT from 13% to 25%) excluded from the seasonal means; impulse in the regression, missing cell in Bai and Ng | documented VAT increase | unchanged (Bai and Ng: new) | `07_cv_forecasts.R` |
| Standardised as main; non-standardised as comparison | very different variances across series; requested by the instructor | unchanged | — |
| Option B: groups for PCR and FarmTreat, divisions for Bai and Wang and Bai and Ng | assumptions of the papers; CV | unchanged | — |

### Number of factors

| Choice | Reason | Status | Where |
|---|---|---|---|
| **PCR and FarmTreat: k = 14 (std), k = 21 (nostd)**; grid k = 1..40 | approved rule: minimum of the `TOTAL` RMSE at h = 12, separately in the two versions; same k for PCR and FarmTreat. Grid extended from 20 to 40 because in nostd the minimum was on the edge (40 = 120 / 3: about 3 months per parameter in the shortest window) | updated | `10_choose_k.R`, `checks_10_choose_k.md` |
| k chosen on `TOTAL` only; `CP111` uses the same k | the main question decides | unchanged | — |
| Robustness: FarmTreat with k = 13 and 15 (std; 20 and 22 in nostd) | number of factors ± 1 | updated | `choose_k.csv` |
| Bai and Wang and Bai and Ng: k = 2 at the division level | fixed in Phase 1 (Bai and Ng criterion; cap k ≤ 5) | unchanged | Phase 1 |
| Bai and Ng with k = 1: **not used** (it was the substitute for Bai and Ng with k = 2 in case ρ₂ < 0.71; removed on 28/10) | No method from which a result is read in the text, nor a substitute for it, is used in Phase 3 without having been evaluated in the CV. Robustness checks in the appendix do not require the CV: they serve to check whether sign and order of magnitude change with a choice, and neither their significance nor their minimum detectable effect is interpreted. In the CV Bai and Ng is present only with k = 2 | **decided 28/10** | — |
| Appendix robustness checks not evaluated in the CV (Bai and Wang with k = 1, Bai and Ng on groups with k = 3, crossed panels): kept | only sign and order of magnitude are read, without significance or minimum detectable effect | **decided 28/10** | design document Sec. 11.2 |

Note: in std k = 14 is a sharp minimum (k = 13: +20%, k = 15: +7% RMSE at 12 months), but the whole
range between 14 and 22 clearly beats the benchmark; in nostd the curve is flat (k between 10 and 26 within 5%).

### Bai and Ng

| Choice | Reason | Status | Where |
|---|---|---|---|
| Croatian series treated like the controls in the PCA of the wide block (standardised with mean and sd up to the origin in the std version, only centred in nostd), then brought back to percentage points | the paper treats the panel uniformly | new | `07_cv_forecasts.R`, function `bai_ng` |
| January 2017 of `CP111` as a missing cell (outside the wide block, filled in the re-estimation) | equivalent to the impulse of the other methods | new | same |
| Intercept corrected so that the Croatian pre-period residual has mean zero | like the Bai and Wang intercept | new | same |
| Tall-wide with and without re-estimation, both in the CV | design document Sec. 9.4 | unchanged | — |
| **Rule for Phase 3: Bai and Ng (k = 2) in the text only if ρ₂ ≥ 0.71** | section 2 | **decided 28/10** | — |
| **Minimum detectable effect of Bai and Ng: main version with the RMSE over all 61 origins.** The one on origins up to June 2018 only as a note: the subsample also changes the period (the benchmark changes too), not only the factor condition | — | new | `11_lasso_mde.R`, `checks_11_lasso_mde.md` |
| **Bai and Wang and Bai and Ng are used for the average effect with its interval, not for the cumulative effect at December 2025** | minimum detectable effect of the 36-month cumulative of 10–12 points for `TOTAL` | new | same |
| 2013 step in Bai and Ng (first step as in Bai and Wang, proposed for the seasonality comparison) | only needed with option B | **not applied** | `12_seasonality_cp111.R` (documentation only) |

CV result: Bai and Ng coincides with Bai and Wang up to the June 2018 origins; after that, the second
factor of the tall block (2021–2022 inflation) does not exist in the wide block and the 36-month forecast
gets worse (`checks_07_cv_forecasts.md`, Bai and Ng section).

### FarmTreat and lasso

| Choice | Reason | Status | Where |
|---|---|---|---|
| Lasso with BIC (at most n/4 series), `glmnet(..., standardize = standardise)` | as in the paper | updated | `07_cv_forecasts.R` |
| Outcome: the lasso rarely selects, and selects series with no economic link; **FarmTreat ≈ PCR** | `TOTAL` std: at least one series in 20 origins out of 61 (almost always `ES_CP073`), difference from PCR 0.008 points per month; `CP111` std: 1–7 series in 33% of the origins, with no link to restaurants and bars | updated (the design document sentence "for `TOTAL` the lasso selects nothing" must be corrected) | `11_lasso_mde.R` |

### Questions, tests and sample

| Choice | Reason | Status |
|---|---|---|
| `TOTAL` main question, with the full analysis: monthly path, cumulative, average effect | interest of the question | unchanged |
| Main tests on `TOTAL`: impact in January 2023 (FarmTreat, test of section 5; minimum detectable effect 0.7 points) and average effect over the 36 months (Bai and Wang; Bai and Ng according to the rule of section 2) | hierarchy fixed in advance, against multiple testing | unchanged (Bai and Ng and impact test: decided 28/10) |
| **`CP111`: secondary test at impact** (January 2023, h = 1); cumulative at 12 and 36 months only descriptive, in the appendix | section 4 | **decided 28/10** (replaces "on `CP111` the same tests, as secondary evidence") |
| Comparison between methods only with the CV RMSE (relative to the benchmark); as a stability check, the subsample of origins up to June 2018. No Diebold–Mariano tests (the v2.8 p-values were also removed from the design document) | the 61 origins are not independent; small differences are not read as wins | **decided 28/10** |
| Post period up to December 2025, no extension | whole years; H3 | unchanged |
| If the methods diverge, more weight to FarmTreat and Bai and Ng | same target, they do not depend on the 36 post-period months | unchanged; if ρ₂ < 0.71 Bai and Ng goes to the appendix (section 2) and Bai and Wang and FarmTreat stay in the text |

## 2. Rule for Bai and Ng in Phase 3 (decided 28 October 2026)

**Before any estimate on Croatia** the canonical correlations are computed between the factors of the
**tall** PCA (European division controls only, January 2005 – December 2025) and those of the
**wide** PCA (controls + Croatia, January 2005 – December 2022), on the pre-period months (2005–2022), with k = 2, as
in the CV diagnostics (`output/phase2_cv/bai_ng_diagnostics.csv`).

**Threshold: ρ₂ ≥ 0.71** (= 1/√2), i.e. ρ₂² ≥ 0.5.

**Rationale.** ρ₂² is the R² of the least shared direction between the two PCAs: we require at least half
of its variation to be common, so that the rotation between the tall and wide PCAs is reliable (Assumption C
of Bai and Ng: strong factors in every block). **It is a decision rule fixed in advance, not a statistical
test.**

**What the CV says** (`TOTAL`, std version, 61 origins; distance between Bai and Ng tall-wide and Bai and Wang pre,
on the level at 36 months):
- when the two blocks see the same factors (origins up to June 2018) ρ₂ is 0.89 on average;
  when the rotation fails (origins from November 2018) ρ₂ is 0.05–0.30;
- **in all 41 origins with ρ₂ ≥ 0.71, Bai and Ng stays within 0.15 points of Bai and Wang** (`CP111`: 37
  origins, within 0.19);
- of the 20 origins with ρ₂ < 0.71, in 8 the distance exceeds 0.5 points (up to 1.7; `CP111` up to 6.9); the
  others stay close to Bai and Wang (for example October–December 2016 and November 2017, with ρ₂ = 0.18–0.68).

The threshold therefore **does not separate the two groups of origins exactly**: it is **conservative**. In the CV it never
accepted a case where the rotation fails, but it rejects some where Bai and Ng would have done fine.

**What is done:**
- **ρ₂ ≥ 0.71:** Bai and Ng is used as planned, also as a bridge between Bai and Wang and FarmTreat.
- **ρ₂ < 0.71:** Bai and Ng with k = 2 goes to the appendix; in the text the average effect is presented with Bai and Wang
  and FarmTreat, without other versions of Bai and Ng. (Bai and Ng with k = 1, foreseen in the first version of the
  rule as a substitute, was removed on 28 October: in the CV Bai and Ng is present only with k = 2, and no method
  from which a result is read in the text, nor a substitute for it, is used in Phase 3 without having been
  evaluated in the CV.)
- **In any case both canonical correlations (ρ₁ and ρ₂) are reported**, not only the outcome of the
  rule, together with the rotation R² per factor.

The rule applies to the main specification (`TOTAL`, std version); for `CP111` and for the nostd
version ρ₁ and ρ₂ are reported as descriptive.

## 3. Seasonality of `CP111`: two blocks (decided 28 October 2026)

**Choice: option A, two blocks (2005–2012, 2013–2022), no step**, as for `TOTAL`.

**Rationale: we stay consistent with `TOTAL` and with the rule approved in v2.12** ("no choice
made by looking at `CP111`"). No file needs to change: it is already the seasonality of scripts 07–11 and of the
`deseas` files of Phase 1.

**Documentation in the appendix.** The script `12_seasonality_cp111.R` and its table
(`output/phase2_cv/tables/seasonality_cp111.csv` and `.tex`) stay as documentation: the appendix
reports the CV table with the three seasonalities, **without Phase 3 estimates with the step**.

CV of `CP111` with the three seasonalities, std version, without the windows containing January 2017 (60 / 49 / 36
origins); benchmark in RMSE, other methods in RMSE relative to the benchmark with the same seasonality (below
1 = beats the benchmark):

| Seasonality | Method | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|
| **two blocks** (chosen) | OLS benchmark (RMSE) | 0.37 | 1.19 | 2.15 |
| | Bai and Wang pre | 0.92 | 0.97 | 1.82 |
| | PCR, k = 14 | 0.91 | 1.04 | 1.26 |
| | FarmTreat, k = 14 | 0.91 | 1.03 | 1.25 |
| | Bai and Ng tall-wide | 0.92 | 0.96 | 2.72 |
| | Bai and Ng with re-estimation | 0.92 | 0.98 | 2.49 |
| one set of means | OLS benchmark (RMSE) | 0.37 | 1.21 | 2.07 |
| | Bai and Wang pre | 0.88 | 0.83 | 1.40 |
| | PCR, k = 14 | 0.87 | 0.92 | 1.11 |
| | FarmTreat, k = 14 | 0.88 | 0.92 | 1.11 |
| | Bai and Ng tall-wide | 0.89 | 0.82 | 2.51 |
| | Bai and Ng with re-estimation | 0.88 | 0.84 | 2.24 |
| one set + 2013 step (v2.8) | OLS benchmark (RMSE) | 0.37 | 1.31 | 2.19 |
| | Bai and Wang pre | 0.88 | 0.83 | 1.04 |
| | PCR, k = 14 | 0.86 | 0.78 | 0.92 |
| | FarmTreat, k = 14 | 0.86 | 0.78 | 0.92 |
| | Bai and Ng tall-wide | 0.88 | 0.82 | 2.04 |
| | Bai and Ng with re-estimation | 0.88 | 0.85 | 1.77 |

Notes on the table:
- The numbers of the benchmark, Bai and Wang and PCR for "one set" and "one set + step" are those of
  Table 25 of design document v2.14 (check of script 12); "two blocks" coincides with script 07.
- Bai and Ng with the step uses the first step described in script 12 (step coefficient estimated
  as in Bai and Wang): it only serves this table and is **not applied** in the estimates.
- Bai and Ng remains worse than Bai and Wang at 36 months with all three seasonalities: it is the problem of the
  2021–2022 factors (section 2), not of seasonality.
- nostd version in the `.csv` file and in the `.tex`.

**What is accepted with this choice (to be stated in the paper).** With two blocks, for `CP111` no method
beats the benchmark at 36 months, and at 12 months only Bai and Wang and Bai and Ng do, narrowly (0.96–0.98, i.e. on a
par). The F test finds no change in the seasonal shape for `CP111` (F = 1.53 net of the factors) and
with one set + step the CV would be better (PCR 0.78 at 12 months, 0.92 at 36); we do not use it because it would be
a choice made by looking at `CP111`. For `CP111` at h = 1, the only horizon of its test (section 4), the
three seasonalities give almost the same error (FarmTreat: relative RMSE 0.86–0.91).

## 4. `CP111`: secondary test at impact (decided 28 October 2026)

**`TOTAL` remains the main and complete analysis** (monthly path, cumulative, average effect). **For
`CP111` the main result is only the impact in January 2023 (h = 1):**

1. **Counterfactual:** FarmTreat, k = 14, std version, estimated up to December 2022.
2. **Effect** = actual − forecast in January 2023, in points on the price level.
3. **Significance, in two ways:**
   - **t = effect / CV RMSE of `CP111` at h = 1**, threshold 1.96. With FarmTreat the RMSE at h = 1 is 0.334
     (60 origins), so an effect of at least 0.65 points in absolute value is significant;
   - **empirical two-sided p-value:** p = (1 + number of CV errors at h = 1 with |e| ≥ |effect|) / 61.
     The errors are the 60 of the `CP111` CV at h = 1 (FarmTreat, same specification, without the window
     containing January 2017), counted in absolute value; the actual effect counts as one of the 61 cases. So the
     p-value is never 0: the minimum is 1/61 (about 0.016).
4. **Robustness:** same test with the OLS benchmark (RMSE at h = 1: 0.367, threshold 0.72) and with Bai and Wang
   pre (0.336, threshold 0.66), each with its own 60 CV errors.

**How the result is read (fixed now, before the estimates).**
- **0.65 points** (FarmTreat; 0.72 with the benchmark, 0.66 with Bai and Wang) is the **significance
  threshold on the estimated effect**: |t| ≥ 1.96.
- **0.9 points** is the **minimum detectable effect** (2.8 × RMSE with FarmTreat): it concerns the **true** effect and
  describes the power of the test (a true effect of 0.9 points is found significant 80% of the time).
  **It is not a threshold on the result.**
- **If the estimated effect is significant and positive:** "significant increase in restaurant prices
  at impact".
- **If the estimated effect is significant and negative:** "significant decrease in restaurant prices
  at impact". Since the expected mechanism of the currency changeover (rounding, menu costs)
  predicts increases, a negative effect must be discussed as an unexpected result, considering first
  other explanations (other Croatian shocks in January 2023, measurement problems), and not attributed to the euro
  without further checks.
- **If it is not significant:** "we rule out effects of the order of 0.9 points or more, which we would have seen with
  good probability; smaller effects remain possible". **Never "the euro had no effect".**

**The cumulative effect of `CP111` at 12 and 36 months goes to the appendix, as descriptive only** (no test).

**Note: on 1 January 2023 Croatia also joined the Schengen area.** The estimated effect therefore
includes everything that happened to Croatia in that month; the euro is the main candidate.

## 5. Impact test for `TOTAL` (decided 28 October 2026)

Decided by the group on 28 October 2026, before looking at any Phase 3 estimate: **the impact of
`TOTAL` is tested exactly like that of `CP111`** (section 4), for consistency.

1. **Counterfactual:** FarmTreat, k = 14, std version, estimated up to December 2022.
2. **Effect** = observed − forecast in January 2023, in points on the price level.
3. **Significance, in two ways:**
   - **t = effect / CV RMSE of `TOTAL` at h = 1** (FarmTreat), threshold |t| ≥ 1.96;
   - **empirical two-sided p-value:** p = (1 + number of CV errors at h = 1 with |e| ≥ |effect|) / 62.
     The errors are the 61 of the `TOTAL` CV at h = 1 (FarmTreat, same specification), counted in
     absolute value; the actual effect counts as one of the 62 cases. The minimum is 1/62 (about 0.016). The largest
     of the 61 errors is 0.54 points: beyond this value p is already at its minimum.
4. **Robustness:** same test with the OLS benchmark and with Bai and Wang pre, each with its own 61 CV
   errors.

**Significance thresholds in points** (1.96 × CV RMSE at h = 1, 61 origins, std version):

| Method | RMSE at h = 1 | Significance threshold | Minimum detectable effect (2.8 × RMSE) |
|---|---|---|---|
| **FarmTreat, k = 14** | 0.239 | **0.47** | 0.67 |
| OLS benchmark | 0.263 | 0.51 | 0.74 |
| Bai and Wang pre, k = 2 | 0.232 | 0.46 | 0.65 |

**How the result is read (fixed now, before the estimates).**
- **About 0.47 points** (FarmTreat; 0.51 with the benchmark, 0.46 with Bai and Wang) is the **significance
  threshold on the estimated effect**: |t| ≥ 1.96.
- **0.7 points** is the **minimum detectable effect** (2.8 × RMSE with FarmTreat, 80% power): it concerns
  the **true** effect and describes the power of the test. **It is not a threshold on the result.**
- **If the estimated effect is significant and positive:** "significant increase in the price level
  at impact".
- **If the estimated effect is significant and negative:** "significant decrease in the price level
  at impact", to be discussed as an unexpected result, considering first other explanations (price
  caps, other Croatian shocks in January 2023, measurement problems).
- **If it is not significant:** "we rule out effects of the order of 0.7 points or more at impact, which we would have
  seen with good probability; smaller effects, such as the Eurostat estimates (0.04–0.18), remain
  compatible with the data". **Never "the euro had no effect".**

**Role of the other inferences on `TOTAL`.** This is the main impact test. The FarmTreat
block inference (36-month blocks of pre-period residuals) is kept for the monthly path and the
cumulative effect; Bai and Wang and Bai and Ng (if ρ₂ ≥ 0.71, section 2) give the average effect over the 36 months with its
interval.

The Schengen note of section 4 also applies here: the January 2023 effect includes everything that
happened to Croatia in that month; the euro is the main candidate.

## 6. Bai and Wang in Phase 3 (decided 28 October 2026)

Decided by the group on 28 October 2026, before looking at any Phase 3 estimate. Specification already
fixed: division controls, k = 2, `deseas` file, std version (main) and nostd (comparison); pre-period
up to December 2022, post period January 2023 – December 2025 (36 months). We follow Bai and Wang (2026), Sec. 5.1
and Appendix A.2. **Difference from the paper:** the average effect over the 36 months (point 2) and the
intercept-only version (point 4) are **our additions**, already foreseen in the design document (Sec. 9.2 and 9.5); the rest
is the paper's procedure.

Notation: b(d) = (a(d), λ(d)')' for d = 0 (pre) and 1 (post), c_t = (1, f_t')', Δλ = λ(1) − λ(0),
τ*_t = c_t' [b(1) − b(0)].

1. **HAC errors.** Newey and West, Bartlett kernel, number of lags L = floor(4 · (T/100)^(2/9)), computed
   on each regression separately: **L = 4 in the pre-period** (T = 216), **L = 3 in the post period** (T = 36), **L = 4
   on the whole sample** (T = 252, only for the intercept-only version). No degrees-of-freedom
   correction.

2. **Variance** (paper, Appendix A.2, eq. A.18–A.21). V_t = V_t^reg + V_t^f.
   - **V_t^reg = c_t' (Σ₀ + Σ₁) c_t**, where Σ_d is the HAC sandwich (X'X)⁻¹ S_d (X'X)⁻¹ of the coefficients of the
     regression of Croatia on (1, f_t) in the pre-period (d = 0) and in the post period (d = 1). The two regressions use different
     months, so the variances add up.
   - **V_t^f = Δλ' Var(f_t) Δλ**, with Var(f_t) = (1/n₁) Q_λ⁻¹ S_t Q_λ⁻¹, Q_λ = (1/n₁) Σ_k λ_k λ_k',
     S_t = (1/n₁) Σ_k λ_k λ_k' e_kt², where k runs over the n₁ = 325 control series, λ_k are the estimated
     loadings and e_kt the idiosyncratic residuals of the PCA. **Q_λ is computed from the estimated loadings, not from the
     eigenvalues.**
   - Month-by-month 95% interval: τ̂*_t ± 1.96 √V_t.
   - **Average effect over the 36 months (our addition):** τ̄* = c̄' [b(1) − b(0)], with c̄ = (1, f̄_post')' and
     f̄_post the mean of the factors in the post period. Variance **c̄' (Σ₀ + Σ₁) c̄ + (1/36²) Σ_t V_t^f** (factor
     errors treated as independent across months); the factor term is also reported separately.
     Interval τ̄* ± 1.96 √Var. Two exact properties, checked in the script: (i) since the post-period OLS residuals
     have mean zero, τ̄* equals the post-period mean of (observed − a(0) − λ(0)' f_t); (ii)
     c̄' Σ₁ c̄ is the HAC long-run variance of the post-period residuals divided by 36.

3. **Chow test:** only the **classical F** for a break in January 2023 in the regression of Croatia on
   (1, f_t), as in the paper (application to California). No HAC Wald version. Alongside, the
   t test of a(1) − a(0) = 0 is reported, with standard error √(Σ₀,aa + Σ₁,aa).

4. **Intercept-only version (our addition, robustness for the short post period):** a single regression over
   January 2005 – December 2025 of y on (1, f_t, 1{t ≥ January 2023}), with λ common to the two periods;
   the effect is the coefficient of the dummy, with HAC error over 252 months (L = 4). It is distinct from the
   "intercept shift" of Sec. 5.3 of the paper.

## 7. Bai and Ng in Phase 3: main version and variance of the average effect (6 November 2026)

**Status: approved with the merge of PR #28, before any Bai and Ng estimate on Croatia.** The choices of sections 1–6 do not change. Premise: ρ₂ = 0.998 ≥ 0.71 (`TOTAL`, std;
`docs/phase3_estimation/rho_diagnostics.md`), so Bai and Ng (k = 2, divisions) goes in the text. References: design document
Sec. 9.4, 9.5, 9.9; project outline step 3.3; Bai and Ng (2021), Sec. 3.1, 4.1 and 5.2. In the formulas: T₀ = 216 pre-period months,
T₁ = 36 post-period months, T = 252. The formula in point 2 is the one in the design document (Sec. 9.4), rechecked against the
paper (Sec. 5.2) on 6 November 2026: it is correct.

### 7.1 Main version: tall-wide with re-estimation

- **Main: tall-wide with re-estimation, a single iteration** (step 5 of Sec. 9.4 of the design document: the
  missing Croatian cell is filled with the tall-wide, a single PCA is redone on the full panel and the
  Croatian common component is recomputed). It is the version the paper recommends (Sec. 4.1).
- **Alongside, in the same table: plain tall-wide.** Same outputs (average effect, interval,
  impact as a comparison), with no test hierarchy: it is a check, not a second test.
- Both are in the CV (`BaiNg_reest`, `BaiNg_tw`), so the rule "no method in the text without
  the CV" is respected. The three implementation choices of section 1 (Croatia treated like the
  controls, January 2017 of `CP111` as a missing cell, intercept with pre-period residual of mean zero) apply
  to both.

**Was re-estimation ever worse in the CV? Yes, but only slightly.** Level RMSE
(`output/phase2_cv/cv_errors.csv`, rows with `used`), re-estimation − plain:

| Series | Version | h = 1 | h = 12 | h = 36 |
|---|---|---|---|---|
| **`TOTAL`** | **std** | −0.001 (−0.3%) | **+0.008 (+0.7%)** | −0.098 (−2.3%) |
| `TOTAL` | nostd | −0.007 (−2.7%) | −0.005 (−0.5%) | **+0.028 (+0.5%)** |
| `CP111` | std | −0.000 (−0.0%) | **+0.020 (+1.7%)** | −0.476 (−8.2%) |
| `CP111` | nostd | −0.000 (−0.0%) | −0.001 (−0.0%) | **+0.004 (+0.1%)** |

- Over all origins re-estimation is worse in 4 cells out of 12, **by at most 1.7%** (0.03 points);
  where it improves, the gain is larger (up to −8.2% for `CP111` std at 36 months), and it is the case where
  the rotation failed (origins from July 2018: `TOTAL` std at 36 months from 5.81 to 5.51).
- **In the origins up to June 2018** (the rotation works, ρ₂ high, as in the actual estimate) re-estimation
  is worse almost everywhere, but always **within 1.9%** (at most +0.06 points: `TOTAL` nostd at 36 months,
  3.22 against 3.16; `TOTAL` std at 36 months 3.62 against 3.58). There the two versions are in practice equal.
- Origin by origin (`TOTAL` std, at 36 months), the absolute error of re-estimation is larger in 39
  origins out of 61: it rarely gains, but gains a lot where it matters.
- Reading (section 1: no wins from small differences): **re-estimation was never materially worse.**
  The choice of the main version follows the paper, not the CV; the CV only says it does not
  contradict it.

### 7.2 Variance of the average effect over the 36 months

**Estimate.** θ̂ = (1/T₁) Σ_{t>T₀} θ̂_t, with θ̂_t = y_t − ŷ_t(0) (observed minus counterfactual, percentage
points per month).

**Formula of the paper (Sec. 5.2; design document Sec. 9.4).** Asymptotic normality at rate min(√T₀, √T₁), with

    V_θ ≈ (1/T₀) · F̄' (F'F/T)⁻¹ Φ (F'F/T)⁻¹ F̄  +  (1/T₁) · σ²_ε

- **first term: error on the Croatian loading** (estimated on the pre-period, hence with T₀ months), projected on the
  mean post-period factors F̄ = (1/T₁) Σ_{t>T₀} F_t;
- **second term: Croatian noise averaged over the 36 months**; σ²_ε is the variance of the Croatian
  idiosyncratic error;
- **Φ** is the long-run variance of F_t ε_t in the months where the loading is estimated:
  Φ = lim Var( T₀^(−1/2) Σ_{t≤T₀} F_t ε_t ) = lim (1/T₀) Σ_{t≤T₀} Σ_{s≤T₀} E(F_t F_s' ε_t ε_s)
  (the same Φ_i as in the distribution of the loadings in Bai, 2003). With errors uncorrelated over time
  it reduces to E(F_t F_t' ε_t²);
- the estimation error of the factors in the post period enters at a smaller order (it is averaged over N₀ = 325 series and over the
  36 months) and is not in the formula.

**How we compute it** (for each version, re-estimation and plain, with its own factors, loading
and residuals; `TOTAL` std main, nostd comparison):

1. **Factor basis:** that of the counterfactual of each version. Plain tall-wide: factors of the
   tall block F̃_t, with rotated Croatian loading H̃_miss λ̃_wide,HR; re-estimation: factors and loading of the
   PCA on the full panel. Scaled to percentage points (multiplied by the Croatian pre-period sd in the
   std version).
2. **Intercept included:** c_t = (1, F_t')' instead of F_t, c̄ = (1, F̄')', because the intercept of the
   counterfactual is also estimated on the pre-period (third implementation choice of section 1).
3. **Moment matrix on the pre-period:** Q = (1/T₀) Σ_{t≤T₀} c_t c_t' (instead of F'F/T: the PCA factors are
   normalised over all 252 months, but the Croatian loading is estimated on the 216 pre-period months).
4. **Croatian pre-period residuals:** ε̂_t = y_t − ŷ_t(0), t ≤ T₀ (with the intercept of choice 3 they have mean zero).
5. **Φ̂** = Newey–West of c_t ε̂_t on the pre-period: Γ̂_j = (1/T₀) Σ_t c_t ε̂_t ε̂_{t−j} c_{t−j}',
   Φ̂ = Γ̂₀ + Σ_{j=1..L} (1 − j/(L+1)) (Γ̂_j + Γ̂_j').
6. **σ²_ε replaced by Ω̂_ε**, HAC long-run variance of ε̂_t on the pre-period: same formula as point 5
   with the scalar ε̂_t in place of c_t ε̂_t.
7. **Lags:** as in Bai and Wang (section 6): Bartlett kernel, L = floor(4·(T/100)^(2/9)) with T = T₀ = 216,
   hence **L = 4**; no degrees-of-freedom correction.
8. **V̂ = (1/T₀) c̄' Q⁻¹ Φ̂ Q⁻¹ c̄ + (1/T₁) Ω̂_ε**; 95% interval θ̂ ± 1.96 √V̂; the two
   terms are also reported separately.

**What comes from the paper and what is ours.**

| Element | Origin |
|---|---|
| Estimator θ̂ as the mean of the 36 θ̂_t, rate min(√T₀, √T₁), two-term structure (loading + noise), Φ, F̄, F'F/T | **paper** (Sec. 5.2) |
| Re-estimation with a single iteration as main, plain tall-wide alongside | **paper** (Sec. 4.1) |
| σ²_ε replaced by a HAC long-run variance (Ω̂_ε); Φ estimated with Newey–West | **ours** (the paper assumes weakly dependent errors; design document Sec. 9.4) |
| Bartlett kernel, L = floor(4·(T/100)^(2/9)) = 4, no degrees-of-freedom correction | **ours**, taken from Bai and Wang (section 6) |
| Intercept included in c_t (third coefficient in the loading term) | **ours**, consequence of choice 3 of section 1 |
| Q computed on the pre-period months instead of F'F/T on the whole sample | **ours** (interpretation: the loading is estimated on the pre-period) |
| Ω̂_ε estimated on the pre-period residuals (not on the post period, where ε_t cannot be separated from θ_t without assuming θ_t constant) | **ours** (implicitly assumes the block stationarity of the paper, Assumption D) |
| The paper estimates σ²_e from the residuals of the other units in the same month (σ² = 1/(N−1) Σ_{i≠j} e_it², assuming equal noise across units); we use the residuals of Croatia alone in the pre-period, with HAC, because Croatian noise may differ from that of the controls and be autocorrelated | **ours** |
| Same formula also applied to plain tall-wide | **ours** (same asymptotics: re-estimation does not change the order of the errors) |

**What is not done** (already decided in sections 1 and 4–5): no cumulative effect at December 2023 or 2025 with Bai and
Ng; no month-by-month intervals (they hold only with normal noise: they would be prediction
intervals); for `CP111` no average effect (section 4).

## 8. FarmTreat block inference (31 October 2026, approved by the group on 7 November 2026)

Technical detail of the design document line "inference with 36-month blocks of pre-period residuals (181
blocks)" (Sec. 9.3), written with step 3.2 (Giulia). It adds no new choices: block length and
use of the pre-period residuals were already fixed; the rest follows the paper (Fan, Masini and Medeiros, 2022) and the
empirical p-value of sections 4 and 5. **Approved by the group on 7 November 2026.** It must be said that it was
written together with the first run of the script and approved after seeing the estimates, not before like
sections 1–6; the parts that do not come from the design document or the paper (points 3–5: quantiles for the bands,
formula for p, p only for the cumulative, average effect = cumulative / 36) were not changed after the estimates.

1. **Residuals:** v_t = observed − FarmTreat counterfactual in the 216 pre-period months (January 2005 –
   December 2022), with the same model as the estimate (factors, OLS and lasso estimated on the pre-period).
2. **Blocks:** all windows of 36 consecutive pre-period months, overlapping: 216 − 36 + 1 = 181.
3. **95% band**, month by month (h = 1, …, 36): for the monthly path, effect_h minus the
   97.5% and 2.5% quantiles of the residual in position h across the 181 blocks; for the cumulative, the same with the sum of the
   first h residuals of each block.
4. **Two-sided p-value, only for the cumulative** (the monthly path is read from the bands, without month-by-month
   tests): p = (1 + number of blocks with |cumulative residual| ≥ |cumulative|) / 182, like the empirical
   p-value of sections 4 and 5. The minimum is 1/182 (about 0.005). **In the text** a p at the minimum is written as
   "larger than any 36-month period of the pre-period", not "p = 0.005": the blocks overlap and
   only 6 of the 36-month periods do not overlap.
5. **Average effect over the 36 months** = cumulative at December 2025 / 36, with the band and p-value of the cumulative.
6. **Use:** monthly path, cumulative at December 2023 and 2025, average effect. **The impact test
   remains that of sections 4 and 5** (CV errors), not the block one.

## 9. Placebo in time (Phase 4, step 4.1; decided 7 November 2026, before any placebo estimate)

Decided by the group on 7 November 2026 and written **before** estimating the placebo. It replaces the two
24-month placebos of the design document (January 2018 and January 2021): **a single placebo, with 36 post-period months** like the
actual result. January 2020 is not done.

1. **Fake date:** January 2017. Pre-period January 2005 – December 2016 (144 months), fake post period January 2017 –
   December 2019 (36 months). **No data after December 2019.**
2. **Data:** treated as at the December 2016 CV origin (origin 25). Croatia has two blocks,
   with the means computed on the months up to December 2016 (the second block is 2013–2016) and also applied to the
   fake post-period months. The controls have 12 seasonal means and standardisation over January 2005 – December
   2019, with the PCA on the same 180 months. `TOTAL` only, std version.
3. **Methods and quantities:** the same as in Phase 3, with the same rules.
   - **Impact in January 2017:** FarmTreat (k = 14); robustness with the OLS benchmark and Bai and Wang (k = 2).
     t = effect / CV RMSE of the method at h = 1; empirical p = (1 + #{|e| ≥ |effect|}) / (n + 1). The
     CV errors at h = 1 are **without the December 2016 origin**, because its error is exactly the
     placebo: n = 60, denominator 61.
   - **FarmTreat cumulative** at December 2017 (12 months) and December 2019 (36 months), with band and p from the
     36-month blocks of fake pre-period residuals (section 8): 144 − 36 + 1 = **109 blocks**,
     p = (1 + #) / 110, minimum about 0.009.
   - **Average effect over the 36 months:** Bai and Wang with the HAC CI of section 6; FarmTreat = cumulative / 36, with
     the blocks.
   - **Bai and Ng:** the rule of section 2 applies. ρ₂ between the tall PCA (controls 2005–2019) and the wide
     (controls and Croatia 2005–2016) is **0.683** (CV diagnostics, origin 25, `TOTAL` std,
     `output/phase2_cv/bai_ng_diagnostics.csv`), i.e. below 0.71. So Bai and Ng is **descriptive only**:
     average effect and January 2017 from the CV, without interval, and it does not enter the reading.
4. **Reading**, quantity by quantity. "No effect found" means:
   - impact: |t| < 1.96 and p ≥ 0.05;
   - cumulative: block p ≥ 0.05;
   - average effect: 95% CI containing zero.

   Alongside, the actual Phase 3 estimates are reported, to compare the order of magnitude. A
   significant effect in the placebo is reported as it is: it means that the method finds "effects" in a period
   without the euro, and it must be written next to the corresponding actual result. **It changes no Phase 3
   estimate or choice.**
5. **Caveat, fixed now:** January 2017 is not an "empty" month for Croatia. VAT on restaurants and bars
   rises from 13% to 25% (the reason for the `CP111` impulse), and `TOTAL` contains it with the weight of `CP111`.
   A positive impact in January 2017 must be read with this caveat.

## 10. Placebo in space (Phase 4, step 4.2; decided 7 November 2026, before any placebo estimate)

Decided by the group on 7 November 2026 (option A) and written **before** estimating the placebo. It is a
**check**, not a main test.

1. **Fake treated countries:** the 14 pool countries in the EU since before 2004: AT, BE, DE, DK, EL, ES, FI, FR,
   IE, IT, LU, NL, PT, SE. The 11 countries that joined from 2004 (CY, CZ, EE, HU, LT, LV, MT, PL, RO, SI, SK) do not
   act as fake treated units, because their series would have to be deseasonalised with different blocks depending on
   EU entry. They stay among the controls, though.
2. **Treated series:** the country's `TOTAL` (`benchmark_TOTAL_raw_inflation`), deseasonalised with **a
   single set** of 12 means computed on the pre-period months (January 2005 – December 2022) and also applied to the post period.
3. **Controls (option A):** the same panel as the actual estimate (groups, `deseas_std`), **with all the
   series of the fake treated country removed**. Croatia never enters the controls. Standardisation is per
   series, so removing columns does not change the others.
4. **Method:** FarmTreat, k = 14, std version, estimated up to December 2022, with the function of
   `18_farmtreat.R`; post period January 2023 – December 2025. `TOTAL` only.
5. **Statistic read:** ratio of post RMSE to pre RMSE (Abadie, Diamond and Hainmueller, 2010), with pre RMSE =
   root mean squared residual over the 216 pre-period months and post RMSE = root mean squared
   monthly effect over the 36 post-period months. For Croatia it is the Phase 3 estimate.
6. **Reading: position of Croatia among the 15 cases** (14 placebos and Croatia), in decreasing order of the
   ratio; p = (1 + number of placebos with ratio ≥ the Croatian one) / 15, with minimum 1/15 ≈ 0.067. **It
   cannot fall below 0.05**: it is reported as "position k out of 15", not as significance.
7. **Descriptive, without reading:** impact in January 2023 and cumulative at December 2025 for each country, with a
   figure of the cumulative paths.
8. **Limitation to declare:** a large country (DE, FR, IT) transmits its shocks to the other countries, so the
   controls track it better and its placebo effect tends to be smaller; by contrast, Croatia
   may look more extreme. It does not change the procedure.

## 11. Placebo in space on the impact of `CP111` (7 November 2026, before estimating it; used from 9 November 2026)

**Status: used in the paper (group decision of 9 November 2026), as a check of the `CP111` result,
not as a test.** Until 9 November it was "prepared, not used": the group had asked to have it ready, without
deciding on its use. This must be declared, and in the paper it is declared (Section 6.3 of the final paper):
- the **rule** (points 1–5 below) was written and committed **before** estimating it (commit `2ee1fa9`, before
  `ea726b8`);
- the decision to **run it** came **after seeing the `TOTAL` results** (sections 9 and 10), even though the
  design document foresaw it as optional ("on `CP111` only if time allows");
- the decision to **use it** came **after seeing its result** (Croatia 1st out of 15).

For this reason it changes no estimate nor the reading fixed in section 4: the impact test of `CP111`
remains the CV one (t = 8.44, p = 1/61). The placebo only says that a jump of that size, relative
to the in-sample error, does not appear in the other 14 countries.

1. **Countries, controls, method:** as in section 10. The fake treated units are the 14 EU countries since before 2004;
   the controls are the panel of the actual estimate without the country's series, with Croatia never among the controls;
   the method is FarmTreat, k = 14, std version, estimated up to December 2022.
2. **Treated series:** the country's `CP111` (column `<country>_CP111` of `controls_groups_raw_inflation`),
   deseasonalised with one set of 12 pre-period means. For the other countries there is no impulse: the
   January 2017 impulse concerns only the Croatian VAT. Croatia is the Phase 3 estimate, with its impulse.
3. **Statistic read: the normalised impact**, |effect in January 2023| / pre RMSE, where pre RMSE is the
   root mean squared residual over the pre-period. For Croatia the pre-period excludes January 2017 (215 months),
   as in the OLS benchmark. It is normalised because the volatility of restaurant prices differs a lot across
   countries. For `CP111` the result is only the impact (section 4), so the ratio of post to pre RMSE
   is not used.
4. **Reading:** position of Croatia among the 15 cases, in decreasing order of the statistic; p = (1 + number
   of placebos with statistic ≥ the Croatian one) / 15, with minimum 1/15 ≈ 0.067. It is reported as "position k out of
   15".
5. **Descriptive:** the raw (non-normalised) impact of each country.
