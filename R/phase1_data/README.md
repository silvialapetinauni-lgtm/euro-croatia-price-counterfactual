# Phase 1 — Data

Scripts to run in order, from the repository root.

| Script | What it does | Output |
|---|---|---|
| `01_download_hicp.R` | downloads HICP indices and weights from Eurostat, counts N, n0, T0 | `data/raw/` |
| `02_check_data.R` | 29 checks of the data against the design document (including the availability of the months for the January 2017 placebo), including the noise of the Croatian series (run after `03`, because it uses `data/processed/`) | `output/phase1_data/data_checks.csv`, `croatian_series_noise.csv`, report in `docs/phase1_data/data_checks.md` |
| `03_transform_data.R` | monthly changes, deseasonalisation (two Croatian blocks), standardisation of the controls | `data/processed/` (see `data/processed/README.md`) |
| `06_factor_diagnostics.R` | diagnostics on the factors of the controls (strength, residual correlation, loading stability, regime change), standardised and non-standardised versions (run after `03`) | `output/phase1_data/factor_diagnostics/`, report in `docs/phase1_data/factor_diagnostics.md` |
