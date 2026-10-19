# Dati

Due cartelle, una per stato del dato:

| Cartella | Cosa contiene | Chi la produce | Si modifica a mano? |
|---|---|---|---|
| [`raw/`](raw/) | dati Eurostat originali, così come scaricati | `R/fase1_dati/01_download_hicp.R` | **no, mai** |
| [`processed/`](processed/) | dati trasformati (variazioni, destagionalizzazione, standardizzazione) pronti per CV e stime | `R/fase1_dati/03_trasforma_dati.R` | no: si rigenerano dallo script |

Percorso nella pipeline:

```
Eurostat ──01_download──► raw/ ──02_verifica (controlli)
                           │
                           └──03_trasforma──► processed/ ──► Fase 2 (CV) ──► Fase 3 (stime) ──► Fase 4 (robustezza)
```

Ogni cartella ha un README con la descrizione dei file e dello step in cui si usano.
