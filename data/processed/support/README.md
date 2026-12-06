# `support/` — service tables

| File | Content | Step |
|---|---|---|
| `calendar` | one row per month: `time`, `year`, `month`, `post` (TRUE from Jan 2023), `block_hr` (1 = 2005–2012, 2 = from 2013), `impulse_CP111_2017` (1 only in Jan 2017) | **all phases**: split pre/post, CV windows, Croatian seasonal blocks |
| `control_standard_deviations` | long format (`panel`, `series`, `mean`, `sd`) of the deseasonalised series used for the `std` version | **Phase 3**: bring the factors back to the original scale; the CV recomputes them for each window instead |
| `series_list` | for each panel (groups, divisions, benchmark_TOTAL, benchmark_CP111) the series included | **all phases**: which series enter; tables of the paper |
| `series_dropped` | series dropped for incompleteness, with the reason (e.g. "48 months missing out of 253") | documentation of the donor pool (paper) |
| `run_date.txt` | date of the last run of `03_transform_data.R` | — |
