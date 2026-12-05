# `benchmark/` — low-dimensional benchmark

The same item as the Croatian series in the other 25 countries: about 25 predictors, for the comparison OLS.
Deseasonalised with 12 means over the whole 2005–2025 sample, **not** standardised (percentage points).

| File | Content | Step |
|---|---|---|
| `benchmark_TOTAL_deseas` | headline index (TOTAL) of the 25 countries | **Phases 2 and 3**: benchmark for HR_TOTAL |
| `benchmark_CP111_deseas` | restaurants and cafés (CP111) of the 25 countries | **Phases 2 and 3**: benchmark for HR_CP111 |
| `benchmark_TOTAL_raw_inflation` | TOTAL of the 25 countries, monthly changes **not** deseasonalised (same columns as `benchmark_TOTAL_deseas`) | **Phase 2 (CV)**: benchmark recomputed for each window; **Phase 4, placebo across countries**: the "fictitious treated" country is deseasonalised with means over its pre-period only (one block) |

In the CV the raw version of CP111 is taken from the `*_CP111` columns of
`../controls_groups/controls_groups_raw_inflation`.
