# Phase 1 — Checks to choose the transformations

One-off analyses that decided the choices then applied in `R/phase1_data/03_transform_data.R`.
They are not needed to regenerate the data: rerun them only to revisit a decision.

| Script | Question | Output |
|---|---|---|
| `04_compare_levels.R` | controls at the ECOICOP group or division level? | `output/phase1_transformation_choices/levels/` |
| `05_cv_dummies_standardisation.R` | Croatian dummies and standardisation: official CV (about 10 minutes) | `output/phase1_transformation_choices/seasonality_standardisation/` |
| `python/phase1_transformation_choices/*.py` | Canova-Hansen, search for shocks, plots on standardisation | same folder, figures in `figures/` |

Summary of the decisions: `docs/phase1_transformation_choices/seasonality_dummy_checks.md`.
