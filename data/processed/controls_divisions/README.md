# `controls_divisions/` — panel of controls, ECOICOP division level

325 series: ECOICOP divisions `CPxx` (e.g. `DE_CP01`) of the 25 control countries (EU27 without HR and BG), complete series only.
Use: alternative with fewer series (k = 2 with Bai and Ng), for comparison and robustness. The same columns, in the same order, in all three files.

| File | Content | Step |
|---|---|---|
| `controls_divisions_raw_inflation` | monthly changes, not deseasonalised | **Phase 2 (CV)**: deseasonalisation and standardisation recomputed in every window |
| `controls_divisions_deseas_nostd` | deseasonalised with 12 means over the whole 2005–2025 sample (mean 0, not scaled) | **Phase 3**: PCA without standardisation (comparison) |
| `controls_divisions_deseas_std` | as above, divided by the 2005–2025 standard deviation (mean 0, sd 1) | **Phase 3**: PCA for the factors |

Means and standard deviations used: `../support/control_standard_deviations`.
