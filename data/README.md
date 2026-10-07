# Dati

## `raw/`

Dati originali così come scaricati da Eurostat. Non vanno modificati a mano.

File attesi:

| File | Contenuto | Fonte |
|---|---|---|
| `prc_hicp_minr.csv` | Indici HICP mensili, ECOICOP v2, base 2025 = 100 (`I25`) | Eurostat, `prc_hicp_minr` |
| `hicp_weights.csv` | Pesi HICP per voce e paese | Eurostat (codice del dataset da verificare) |

Si possono ottenere con `R/01_download_data.R` oppure dal Data Browser di Eurostat
(formato CSV "SDMX-CSV", tutte le date, tutti i paesi, unità `I25`).
Se caricate i file a mano, annotate qui sotto la data del download: Eurostat rivede le serie.

| File | Data download | Chi |
|---|---|---|
| | | |

## `processed/`

Dati prodotti dagli script (filtri, variazioni log mensili, destagionalizzazione,
standardizzazione). Si possono sempre ricreare da `raw/`.
