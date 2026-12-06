# Phase 3, step 3.0 — Diagnostics of the Bai and Ng rotation (28 October 2026)

Script: [`R/phase3_estimation/13_rho_diagnostics.R`](../../R/phase3_estimation/13_rho_diagnostics.R). Output:
`output/phase3_estimation/rho_diagnostics.csv`. Rule fixed on 28 October 2026 before any estimate
(`docs/pre_registered_choices.md`, section 2; design document, Bai and Ng section; tag `pre-registration-2026-10-28`).

**This is the first step of Phase 3, done before any estimate on Croatia.** The script uses the Croatian
series on the pre-period only (truncated at December 2022 right after reading) and computes only the rotation between
the two PCAs: no counterfactual, no effect, no Croatian quantity after December 2022.

## What is computed

- **Tall PCA:** controls only (325 division series), January 2005 – December 2025, `deseas` files
  (12 seasonal means and, in the std version, standardisation over the whole period, as in the CV).
- **Wide PCA:** controls + Croatian series, January 2005 – December 2022 only (216 months). Croatia treated
  as in the CV (Bai and Ng choice 1): `hr_deseas_2blocks`, standardised with the pre-period mean and sd in the
  std version, only centred in nostd; for `CP111` January 2017 is a missing cell.
- **k = 2.** Canonical correlations ρ₁ ≥ ρ₂ between the two tall and the two wide factors over the pre months; (uncentred)
  R² of the rotation per factor (loadings of the tall controls regressed on the wide ones).

## Result

| Series | Version | Role | ρ₁ | ρ₂ | R² factor 1 | R² factor 2 |
|---|---|---|---|---|---|---|
| **`TOTAL`** | **std** | **rule** | **0.999** | **0.998** | **0.975** | **0.973** |
| `TOTAL` | nostd | descriptive | 0.999 | 0.992 | 0.991 | 0.979 |
| `CP111` | std | descriptive | 0.999 | 0.998 | 0.973 | 0.971 |
| `CP111` | nostd | descriptive | 0.999 | 0.992 | 0.991 | 0.978 |

## Decision applied

**`TOTAL`, standardised version: ρ₂ = 0.998 ≥ 0.71 → Bai and Ng (k = 2) is used in the main text as
planned**, also as a bridge between Bai and Wang and FarmTreat, with its interval for the average effect.

The two PCAs see the same two factors: this is the case in which, in the CV, Bai and Ng coincided with Bai and Wang
(ρ₂ on average 0.89 in the origins up to June 2018), not the one in which the rotation failed (0.05–0.30).
As anticipated in the design document, in the actual estimate the wide block runs up to December 2022 and already contains the
2021–2022 inflation factor, which was missing in the last CV origins. ρ₂ is also higher than the
maximum observed in the CV (0.99).

`CP111` and the non-standardised version: descriptive only (no decision), all with ρ₂ ≥ 0.99.

## Consistency check

With a fictitious end of the pre-period in December 2019 and the tall block up to December 2022 (like origin 61
of the CV), rebuilt from the raw files with Croatia truncated at December 2019, the same function
recovers the correlations in `output/phase2_cv/bai_ng_diagnostics.csv` for that origin: **maximum
difference 4·10⁻¹⁶** on ρ₁, ρ₂ and the R², for `TOTAL` and `CP111`, in both versions (`TOTAL` std:
ρ₂ = 0.139, the CV value). The check is in the script (`stopifnot`).
