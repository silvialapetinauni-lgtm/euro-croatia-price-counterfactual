# `controls_groups/` — panel of controls, ECOICOP group level

1,113 series: ECOICOP groups `CPxxx` (e.g. `DE_CP011`) of the 25 control countries (EU27 without HR and BG), complete series only.
Use: main choice for FarmTreat and PCR (k = 3 with Bai and Ng). The same columns, in the same order, in all three files.

| File | Content | Step |
|---|---|---|
| `controls_groups_raw_inflation` | monthly changes, not deseasonalised | **Phase 2 (CV)**: deseasonalisation and standardisation recomputed in every window |
| `controls_groups_deseas_nostd` | deseasonalised with 12 means over the whole 2005–2025 sample (mean 0, not scaled) | **Phase 3**: PCA without standardisation (comparison) |
| `controls_groups_deseas_std` | as above, divided by the 2005–2025 standard deviation (mean 0, sd 1) | **Phase 3**: PCA for the factors |

Means and standard deviations used: `../support/control_standard_deviations`.
