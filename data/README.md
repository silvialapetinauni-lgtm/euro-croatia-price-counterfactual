# Dati

## `raw/`

Dati originali così come scaricati da Eurostat. Non vanno modificati a mano.

File presenti:

| File | Contenuto | Fonte |
|---|---|---|
| `hicp_minr_I25.rds` | Indici HICP mensili, ECOICOP v2, base 2025 = 100, 1996-01 – 2025-12, UE27 + NO, IS, CH | Eurostat `prc_hicp_minr` |
| `hicp_iw.rds` | Pesi delle voci (per mille), annuali 2005–2025 | Eurostat `prc_hicp_iw` |
| `conteggi.csv` | N, n0, T0 per livello COICOP | prodotto da `R/fase1_dati/01_download_hicp.R` |

Si ottengono con `R/fase1_dati/01_download_hicp.R`. Eurostat rivede le serie: annotare la data del download.

| File | Data download | Chi |
|---|---|---|
| `hicp_minr_I25.rds`, `hicp_iw.rds` | ottobre 2026 | |

## `processed/`

Dati trasformati secondo il MEMORANDUM v2.11, prodotti da `R/fase1_dati/03_trasforma_dati.R`
(variazioni log mensili, destagionalizzazione, standardizzazione dei controlli).
Si possono sempre ricreare da `raw/`. Elenco e contenuto di ogni file in
[`processed/README.md`](processed/README.md).
