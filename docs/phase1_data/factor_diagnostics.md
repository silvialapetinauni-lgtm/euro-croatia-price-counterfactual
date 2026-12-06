# Factor diagnostics (Phase 1b, step 1b.4)

Output of `R/phase1_data/06_factor_diagnostics.R` (design document v2.12, Sec. 8.7). Full tables
in `output/phase1_data/factor_diagnostics/`, figures in `.../figures/`.

**Data.** Controls only (EU without HR and BG), so there is no firewall issue: the whole period
2005–2025 is used (T = 252), as in the PCA of the methods. Panels: divisions (N = 325) and groups
(N = 1,113), deseasonalised with one set of means over the whole sample. Two versions: standardised
(main) and non-standardised (comparison).

**Summary.**

1. In the standardised version there is **one strong, pervasive factor** (it touches 34–45% of the series, in
   all 25 countries, with no dominant country or item) and a few weaker factors with a clear economic
   content at the division level (2nd = transport/energy, 3rd = clothing). Without standardisation the
   first factors are concentrated on a few volatile items.
2. After the factors a **block correlation** remains between items of the same country: for the groups it is strong
   within the same division (0.13 against 0.06 between different countries), for the divisions it is small (0.08 against
   0.07). This supports the choice of divisions for Bai and Wang (design document Sec. 5.3).
3. The 2021–2025 **loadings** do not change more than they normally change between two pre-period
   windows, but at the division level the two factors **swap places**: in 2021–2025 the first factor is
   general inflation, no longer energy.
4. **Regime change**: in the standardised version the ratio between the first and second eigenvalue rises
   sharply from 2022 (peak between late 2022 and early 2023) and at the end of 2025 it is still above
   pre-2021 levels. This is the signal described by Ahn and Luciani (2024): more commonality precisely in the post period. It must be read
   with care in the split of the Bai and Wang effect between intercept and loadings, and it is the reason
   for the January 2021 placebo.

## 1. Factor strength

For each factor j: R² of each series on factor j alone; "series touched" = series with R² > 0.05; share
of the country and of the ECOICOP division with the highest sum of R². Scree plot in the two versions:
`figures/scree_two_versions.png`.

**Standardised**

| Panel | Factor | Variance explained | Series touched | Countries | Main country | Main division |
|---|---|---|---|---|---|---|
| Divisions | 1 | 8.7% | 147 (45%) | 25 | PL 9% | CP01 food 23% |
| | 2 | 5.0% | 42 (13%) | 24 | LU 6% | **CP07 transport 72%** |
| | 3 | 3.2% | 50 (15%) | 24 | DK 8% | **CP03 clothing 50%** |
| | 4 | 2.8% | 55 (17%) | 21 | IE 9% | CP03 17% |
| | 5 | 2.3% | 41 (13%) | 18 | RO 11% | CP01 16% |
| Groups | 1 | 6.7% | 382 (34%) | 25 | PL 12% | CP05 furnishings 23% |
| | 2 | 2.9% | 201 (18%) | 25 | IE 7% | CP07 16% |
| | 3 | 2.4% | 123 (11%) | 25 | IT 7% | CP07 33% |
| | 4 | 2.2% | 136 (12%) | 24 | RO 13% | CP07 24% |
| | 5 | 2.1% | 158 (14%) | 25 | EL 8% | CP07 13% |

**Non-standardised**

| Panel | Factor | Variance explained | Series touched | Countries | Main division |
|---|---|---|---|---|---|
| Divisions | 1 | 13.4% | 35 (11%) | 23 | **CP03 clothing 56%** |
| | 2 | 7.9% | 21 (6%) | 15 | CP07 19% |
| | 3 | 7.2% | 31 (10%) | 18 | CP03 34% |
| Groups | 1 | 7.4% | 99 (9%) | 25 | CP07 26% |
| | 2 | 4.6% | 108 (10%) | 25 | CP03 30% |
| | 3 | 4.2% | **2 (0%)** | 1 | DE 22% (local factor) |

How to read it:

- **Standardised: the 1st factor is pervasive.** It touches almost half of the divisions and a third of the groups,
  in all countries, and no country weighs more than 12%: it is a common European movement, not a
  country shock. This is what theory asks of a strong factor.
- **At the division level factors 2 and 3 are interpretable**: transport (fuels, 72%) and clothing
  (sales, 50%). This matches Table 7 of the design document (72% and 50%).
- **Without standardisation** the 1st division factor touches only 11% of the series and is half
  clothing; the 3rd group factor touches 2 series of a single country: it is a *local* factor, not
  pervasive. This is why the criteria for k give 12–15 factors without standardisation and why
  the R² of TOTAL collapses in that version (step 1b.3).

## 2. Residual correlation

Mean |corr| between residuals after k factors (`2_residual_correlation.csv`).

| Panel | Version | k | Same country | Different countries | Same country, same division | Same country, different division |
|---|---|---|---|---|---|---|
| Divisions | std | 2 | 0.083 | 0.067 | — | — |
| | std | 3 | 0.083 | 0.067 | — | — |
| | std | 4 | 0.081 | 0.065 | — | — |
| Groups | std | 2 | 0.080 | 0.062 | **0.129** | 0.076 |
| | std | 3 | 0.081 | 0.062 | **0.129** | 0.077 |
| | std | 4 | 0.079 | 0.062 | **0.126** | 0.076 |
| Divisions | nostd | 3 | 0.111 | 0.087 | — | — |
| Groups | nostd | 3 | 0.103 | 0.074 | 0.157 | 0.098 |

How to read it:

- For the groups, the residuals of "sibling" items (same country, same division) are twice as correlated as
  those between different countries (0.13 against 0.06), and the gap **does not shrink when factors are added** (k = 2,
  3, 4): it is not a missing factor, it is block idiosyncratic correlation (same statistical source,
  same market). It violates the independent-errors assumption of Bai and Wang (Assumption A.3); at the
  division level the gap almost disappears (0.08 against 0.07). This reproduces Table 7 of the design document.
- For FarmTreat this correlation is not a problem: it is what the lasso on the residuals exploits.
- Without standardisation the residual correlation is higher everywhere.

## 3. Loading stability (hypothesis H2)

Separate PCAs on the two periods, generalised correlation of Pelger and Xiong (2022) between the loadings:
it ranges from 0 to k; k = same space. Reference: two pre-period windows, 2005–2012 against 2013–2020, to
know how much they change "usually" (`3_loading_stability.csv`).

| Panel | Version | k | 2005–2020 vs 2021–2025 | Reference 2005–2012 vs 2013–2020 |
|---|---|---|---|---|
| Divisions | std | 1 | 0.14 | 0.56 |
| | std | **2** | **0.95** | 0.79 |
| | std | 3 | 1.00 | 1.03 |
| Groups | std | 3 | 0.36 | 0.42 |
| | std | 5 | 1.02 | 0.92 |
| Divisions | nostd | 2 | 0.41 | 0.99 |
| Groups | nostd | 3 | 0.61 | 0.54 |

How to read it:

- The values are far from k even in the reference: with 60–96 months per period the loadings of the
  weak factors are estimated with a lot of noise. This is why the right comparison is with the reference,
  not with k.
- **Divisions, k = 2 (Bai and Wang): 2021–2025 is not less stable than usual** (0.95 against 0.79).
- **With k = 1 the value collapses (0.14)**: the two factors swap places. In 2005–2020 the 1st
  factor is transport/energy (63%) and the 2nd food and services; in 2021–2025 the 1st is general
  inflation (food, furnishings) and the 2nd transport (55%). The 1st pre factor and the 2nd post factor
  have correlation 0.71. The two-factor space stays; the relative importance changes.
- For the groups the post stability is like the reference (0.36 against 0.42 with k = 3).
- Without standardisation, at the division level the two-factor space changes much more than usual (0.41
  against 0.99).

## 4. Regime change (Ahn and Luciani, 2024)

Ratio between the 1st and 2nd eigenvalue of the correlation (std) or covariance (nostd) matrix of the
controls over rolling 5- and 10-year windows, month by month; axis = end of the window
(`4_regime_rolling_windows.csv`, figure `figures/regime_eigenvalue_ratio.png`). The 10-year
windows start in December 2014, the first with 10 years of data.

| Panel | Version | Window | Mean up to 2020 | Mean from 2021 | Maximum (month) | Dec 2025 |
|---|---|---|---|---|---|---|
| Divisions | std | 5 years | 1.39 | **2.02** | 2.80 (Nov 2022) | 1.88 |
| | std | 10 years | 1.65 | **2.31** | 2.81 (Nov 2022) | 2.16 |
| Groups | std | 5 years | 1.29 | **1.89** | 2.53 (Feb 2023) | 1.63 |
| | std | 10 years | 1.39 | **2.74** | 3.60 (Mar 2023) | 2.62 |
| Divisions | nostd | 5 years | 1.79 | 1.43 | 3.84 (Dec 2009) | 2.02 |
| Groups | nostd | 5 years | 1.45 | 1.18 | 2.26 (Feb 2015) | 1.30 |

How to read it:

- **Standardised version: the ratio rises sharply from 2022**, peaking between November 2022 and
  March 2023, i.e. during the inflation wave: a single factor dominates more than usual, many items
  move together. At the end of 2025 it falls but stays above pre-2021 levels. This is the "regime of greater
  commonality" of Ahn and Luciani (2024).
- **What it implies for the project** (design document Sec. 8.7 and 12): hypothesis H2 (stable control
  loadings) is at risk precisely in the post period. It does not invalidate the methods (the factor space at the divisions is
  stable, point 3), but the **split of the Bai and Wang effect between intercept and loadings must be
  read with care**: a change in the Croatian loadings from 2022 may reflect the new European regime and
  not the euro. This is checked by the January 2021 placebo and by the intercept-only version.
- In the non-standardised version the ratio does not rise: there the first eigenvalues reflect the most
  volatile items, not commonality.
