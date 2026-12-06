# `data/raw/` — original data

Data downloaded from Eurostat with `R/phase1_data/01_download_hicp.R`. **Never edited by hand**:
every transformation goes through a script. To download again, delete the file and rerun the script
(Eurostat revises the series: note the download date).

| File | Content | Format | Used in |
|---|---|---|---|
| `hicp_minr_I25.rds` | monthly HICP indices, ECOICOP v2 (Eurostat `prc_hicp_minr`), base 2025 = 100 (`I25`); Jan 1996 – Dec 2025; EU27 + NO, IS, CH; 553 codes (TOTAL, divisions `CPxx`, groups `CPxxx`, classes, subclasses, special aggregates) | long: `unit`, `coicop18`, `geo`, `time` (`"YYYY-MM"`), `values` | **input of everything**: checks (02), transformations (03), checks on the choices (04, 05, python) |
| `hicp_iw.rds` | item weights, per thousand, annual 2005–2025 (Eurostat `prc_hicp_iw`) | long: `coicop18`, `statinfo`, `geo`, `time` (`"YYYY"`), `values` | checks (02) |
| `counts.csv` | number of complete series by ECOICOP level: N controls (25 countries), with NO/IS/CH, Croatian items n0, T0 = 216, ratio N/T0 | one row per level | Phase 1, choice of the level of the controls (groups: N = 1,113; divisions: N = 325) |

Download: October 2026. Note: Greece is `EL`, not `GR`; do not mix with the old
`prc_hicp_midx` (ECOICOP v1, base 2015).
