# Fase 1 — Verifiche per scegliere le trasformazioni

Analisi una tantum che hanno deciso le scelte poi applicate in `R/fase1_dati/03_trasforma_dati.R`.
Non servono per rigenerare i dati: si rilanciano solo per rivedere una decisione.

| Script | Domanda | Output |
|---|---|---|
| `04_confronto_livelli.R` | controlli a livello di gruppi o di divisioni ECOICOP? | `output/fase1_scelte_trasformazioni/livelli/` |
| `05_cv_dummy_standardizzazione.R` | dummy croate e standardizzazione: CV ufficiale (circa 10 minuti) | `output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/` |
| `python/fase1_scelte_trasformazioni/*.py` | Canova-Hansen, ricerca di shock, grafici sulla standardizzazione | stessa cartella, figure in `figure/` |

Sintesi delle decisioni: `docs/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.md`.
