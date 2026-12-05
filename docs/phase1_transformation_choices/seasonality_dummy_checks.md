# Deseasonalisation, breaks, dummies and standardisation: decisions (16 October 2026)

Checks for Section 5.5 of the design document. Scripts (run from the repository root):

```
pip install numpy pandas pyreadr matplotlib
python3 python/phase1_transformation_choices/seasonality_dummy_checks.py   # Canova-Hansen, shock search, break tests
python3 python/phase1_transformation_choices/standardisation_checks.py    # standardisation + figures
Rscript R/phase1_transformation_choices/05_cv_dummies_standardisation.R    # cross-validation (about 2 minutes)
```

Results in `output/phase1_transformation_choices/seasonality_standardisation/`, figures in
`output/phase1_transformation_choices/seasonality_standardisation/figures/standardisation_*.png`.

| Question | Decision |
|---|---|
| Deseasonalisation | monthly log-differences minus the mean of each calendar month, on TOTAL, CP111 and the controls |
| TOTAL | two sets of monthly means (2005-2012 and 2013-2022), break only in the shape of seasonality |
| CP111 | one set of means; impulse in January 2017 (VAT), month also excluded from the January mean; no step |
| Other dummies | none |
| Standardisation of the controls | yes |

Rule: a break or a dummy enters only if a test on the pre-period is significant or if there is a
documented event, specific to Croatia and clearly visible in the data.

---

## 1. Deseasonalisation

For each series yₜ = 100·(log Pₜ − log Pₜ₋₁) is computed, and from each month the mean of
its calendar month is subtracted. Croatian means only on the pre-period (up to December 2022), control means
on the whole sample (they are not treated).

- **Seasonality is deterministic** (Canova-Hansen test, below): subtracting the monthly
  means, i.e. regressing on 12 monthly dummies, is the correct treatment.
- **No seasonal differences (Δ12):** they over-difference. The lag-12 autocorrelation
  of Δ12 y is −0.27 for TOTAL and −0.23 for CP111, significant (band ±0.14).
- **On TOTAL too, not only on CP111:** the factors are estimated on deseasonalised
  controls. A seasonal Croatian series would confuse the January sales with the
  euro effect, which is measured precisely in January 2023.
- **Croatian pre-period only and no X-13:** so January 2023 does not enter its own mean and
  no post-period data are used.

Canova-Hansen test (H0: stable deterministic seasonality; 5% critical value: 2.75):

| Series | Sample | L |
|---|---|---|
| TOTAL | 2005-2022, one set of means | 2.92 with the factors: **rejected** |
| TOTAL | 2005-2012 / 2013-2022 | 1.56 / 2.14 |
| TOTAL | 2005-2022 with the 2013 break | 1.12 |
| CP111 | 2005-2022, one set of means | 2.20 |

## 2. Seasonal break of TOTAL in 2013

**Decision.** Two sets of 12 monthly means (2005-2012 and 2013-2022). From each set its own
mean is subtracted and the average growth of the whole 2005-2022 is added. In this way the break
changes which months are expensive or cheap, but not the average growth of the counterfactual.

- **The shape changes:** Canova-Hansen rejects with one set and does not reject with the break;
  the F test of the design document is 6.3 with its maximum in 2013; in the 1-month cross-validation
  two sets forecast better than one in all cases.
- **Average growth does not change:** the test for a level shift in 2013 (Andrews sup-F) is
  6.94, below the 10% threshold (7.17).
- **CP111:** Canova-Hansen never rejects, so one set of means is enough.

**What happened** (economic explanation; the Croatian Bureau of Statistics documents no methodological break).
Average contribution of each division to the change in TOTAL, in percentage points:

| | January 2005-12 | January 2013-22 | July 2005-12 | July 2013-22 |
|---|---|---|---|---|
| Housing and energy | +0.18 | −0.03 | +0.08 | +0.02 |
| Transport | +0.09 | −0.04 | +0.05 | +0.04 |
| Food | +0.44 | +0.36 | −0.35 | −0.03 |
| Clothing (sales) | −0.54 | −0.56 | −0.57 | −0.55 |
| Restaurants and accommodation services | +0.01 | +0.01 | +0.32 | +0.54 |
| **TOTAL** | **+0.38** | **−0.15** | **−0.25** | **+0.32** |

- **January:** until 2010-11 administered prices (electricity, gas, heating,
  tariffs, excise duties) rose at the start of the year. After EU entry and energy
  liberalisation they are updated in other months (e.g. May 2012, April 2022). Sales
  weigh the same in the two periods.
- **July:** rises for food and for restaurants and accommodation services, i.e. because of tourism.

Sentence for the design document: *"From 2013 Croatian seasonality changes: the January increase in
administered prices disappears and the summer peak linked to tourism grows. For this reason the
monthly means of TOTAL are computed separately for 2005-2012 and 2013-2022."*

## 3. Dummies

Shock search: t of an impulse in each month of the pre-period regression. Bonferroni
threshold at 5% over 216 months = 3.71.

**CP111: impulse in January 2017, no step.**
- On 1 January 2017 VAT on catering rose from 13% to 25%: a documented event,
  specific to Croatia, very visible in the data (+1.87% in the month, t = 6.7).
- Without the impulse the shock would contaminate the **Croatian loadings, the intercept and the January
  mean** (not the factors, which are estimated on the controls only). The January mean
  would go from 0.13 to 0.23 and the January 2023 effect would come out about 0.1
  points lower. This is why January 2017 is also excluded from the January mean.
- The **step from 2013 is dropped**:
  - it is not significant (t = 1.5; sup-F 4.0-5.7 against a threshold of 8.85);
  - relative to the median of the 25 countries, Croatian restaurants do not accelerate in 2013 (gap
    −0.44 in 2006-12, −0.47 in 2013-16): the "higher" growth comes from 2017 (VAT) and
    from 2022;
  - no event explains it;
  - the cross-validation does not justify it: the rankings flip between groups and
    divisions, because at 12 and 36 months the errors are dominated by 2022 inflation.

**TOTAL: no dummy.**

| Month | Event | t |
|---|---|---|
| March 2012 | standard VAT 23 → 25% | 2.2 |
| May 2012 | electricity (+20%) and gas (+22%) tariffs | 3.0-3.5 (below threshold) |
| January 2017 | catering VAT: restaurants weigh 5.5% of TOTAL | 0.9 |
| April 2022 | regulated gas and electricity prices | 4.3-4.7 |

April 2022 exceeds the threshold, but it is how Croatia passed on the European energy
shock, not a Croatia-only shock: it is not corrected.

**Controls: no dummy.** They are only used to estimate the factors and are not treated.

## 4. Standardisation of the controls

**Decision:** each control has mean 0 and variance 1 before the PCA and the lasso. The Croatian
series are not standardised, so the effect stays in percentage points.

Same unit does not mean same variability. Without standardisation the PCA chases the few
most volatile series:

| | Standardised | Non-standardised |
|---|---|---|
| Series that really matter in factors 1/2/3 (groups, out of 1,113) | 326 / 294 / 181 | 23 / 15 / **1** |
| First division factor | food, furniture, restaurants... | 92% clothing |
| Number of factors (Bai and Ng), groups / divisions | 3 / 2 | 15 / 13 |
| Pre-period R² of TOTAL, groups / divisions | 0.43 / 0.53 | 0.00 / 0.00 |
| Pre-period R² of CP111, groups / divisions | 0.43 / 0.44 | 0.01 / 0.02 |
| 36-month forecast error, CP111 (groups) | 2.1 | 6.3 |

The standard deviations of the groups range from 0.04 (German rents) to 11.8: a ratio of
270 to 1. The 5% most volatile series make up 49% of the variance.

![Examples](../../output/phase1_transformation_choices/seasonality_standardisation/figures/standardisation_1_examples.png)

![Standard deviations](../../output/phase1_transformation_choices/seasonality_standardisation/figures/standardisation_2_std_dev.png)

![Factor composition](../../output/phase1_transformation_choices/seasonality_standardisation/figures/standardisation_5_factor_composition_divisions.png)

The first standardised factor (blue) shows the 2021-22 energy shock, a real European
driver; the non-standardised one (orange) is seasonal noise from a few items.

![First factor](../../output/phase1_transformation_choices/seasonality_standardisation/figures/standardisation_6_first_factor.png)

## 5. Note on groups or divisions

The seasonality of the controls also changes over time: Canova-Hansen rejects it in 30%
of the divisions (mostly clothing and restaurants and accommodation services). For the groups this
change ends up in two of the factors, for the divisions hardly at all: one more argument for the
divisions.

## Sources

- April 2022: [Lider](https://en.lider.media/2022/03/31/from-april-1-gas-prices-will-increase-by-an-average-of-16-percent-electricity-by-an-average-of-9-6-percent),
  [Total Croatia News](https://total-croatia-news.com/lifestyle/croatian-electricity-prices/)
- May 2012: [HEP, conference call of 2 May 2013](https://www.hep.hr/UserDocsImages/dokumenti/odnosi-s-investitorima/prezentacije/HEP_Transcript_to_02May2013_Conference_Call_PDF.pdf),
  [tportal](https://www.tportal.hr/biznis/clanak/cacic-cijena-struje-ce-porasti-vise-od-13-5-posto-20120410)
- Catering VAT 2017: [Total Croatia News](https://total-croatia-news.com/news/business/cafes-and-restaurants-complain-about-vat-increase/),
  [CROSBI](https://www.bib.irb.hr/1035845)
