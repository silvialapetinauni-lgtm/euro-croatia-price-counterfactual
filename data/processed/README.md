# `data/processed/` — transformed data

Produced by `R/phase1_data/03_transform_data.R` from `data/raw/hicp_minr_I25.rds`
(date of the last run in `support/run_date.txt`). Never edited by hand:
to change them, change the script and rerun it (about 20 seconds).

## Common format

- Every file exists as `.rds` (for R) and `.csv` (for Python or Excel), with the same content.
- "Wide" files: one row per month, Jan 2005 – Dec 2025 (252 months: 216 pre, 36 post);
  first column `time`, then one column per series with id `COUNTRY_ITEM` (e.g. `DE_CP011`).
- Values: monthly changes y_t = 100 × (log P_t − log P_{t−1}), in percentage points.
- No missing values.

## Subfolders and pipeline steps

| Folder | What it contains | Step in which it is used |
|---|---|---|
| [`croatia/`](croatia/) | the treated series HR_TOTAL and HR_CP111: raw, deseasonalised with two blocks, seasonal means | Phase 2 (raw, recomputed for each window), Phase 3 (deseasonalised + means to go back to levels) |
| [`controls_groups/`](controls_groups/) | panel of controls at the ECOICOP group level (1,113 series, 25 countries) | Phase 2 (raw), Phase 3 (PCA/factors: `std` or `nostd`) |
| [`controls_divisions/`](controls_divisions/) | panel of controls at the ECOICOP division level (325 series) | like the groups, as an alternative / robustness |
| [`benchmark/`](benchmark/) | the same item in the other 25 countries (TOTAL, CP111); TOTAL also not deseasonalised | Phases 2 and 3: low-dimensional benchmark (OLS); Phase 4: placebo across countries (raw TOTAL) |
| [`support/`](support/) | calendar, standard deviations, lists of series | in all phases, for time indices, dummies and checks |

## Choices

- **Completeness**: a series (country × item pair) is kept if it has all levels from Dec 2004 to
  Dec 2025, positive; only that series is dropped, not the item in the other countries.
- **Croatia**: seasonal means in two blocks (2005–2012, 2013–2022, break at EU accession),
  computed on the pre-period only; the post-period (2023–2025) uses block 2 and enters no mean.
  For HR_CP111, January 2017 (VAT on restaurants) is excluded from the mean of the Januaries but
  stays in the series. No level step for CP111.
- **Controls and benchmark**: a single set of 12 means over the whole 2005–2025 sample, no break.
- **Standardisation**: controls only (mean 0, sd 1 over 2005–2025). Croatia and the benchmark
  stay in percentage points.
- **CV**: seasonal means and standardisation are recomputed in every window starting from the
  `*_raw_inflation` files; the deseasonalised files here use the whole sample.
