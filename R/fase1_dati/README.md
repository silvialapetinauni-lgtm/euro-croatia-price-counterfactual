# Fase 1 — Dati

Script da eseguire in ordine, dalla cartella principale del progetto.

| Script | Cosa fa | Output |
|---|---|---|
| `01_download_hicp.R` | scarica indici HICP e pesi da Eurostat, conta N, n0, T0 | `data/raw/` |
| `02_verifica_dati.R` | 29 controlli dei dati rispetto al memorandum (tra cui la disponibilità dei mesi per il placebo di gennaio 2017), compreso il rumore delle serie croate (va lanciato dopo `03`, perché usa `data/processed/`) | `output/fase1_dati/verifica_dati.csv`, `rumore_serie_croate.csv`, report in `docs/fase1_dati/verifica_dati.md` |
| `03_trasforma_dati.R` | variazioni mensili, destagionalizzazione (due blocchi croati), standardizzazione dei controlli — MEMORANDUM v2.11 | `data/processed/` (vedi `data/processed/README.md`) |
| `06_diagnostiche_fattori.R` | diagnostiche sui fattori dei controlli (forza, correlazione dei residui, stabilità dei caricamenti, cambio di regime), versione standardizzata e non — memorandum Sez. 8.7 (va lanciato dopo `03`) | `output/fase1_dati/diagnostiche_fattori/`, report in `docs/fase1_dati/diagnostiche_fattori.md` |
