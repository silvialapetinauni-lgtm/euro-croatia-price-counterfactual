# Fase 2 — Cross-validation rolling

Qui vanno gli script della cross-validation rolling-origin sul solo pre-trattamento
(finestra iniziale 120 mesi, orizzonte 36, 61 origini) e del confronto fuori campione
dei tre metodi (Bai e Wang, FarmTreat, benchmark).

Input: i file `*_inflazione_grezza` in `data/processed/croazia/` e `data/processed/controlli_*/` (in ogni finestra si ricalcolano medie
stagionali e standardizzazione) e `data/processed/supporto/calendario`.
Output: `output/fase2_cv/`. Numerazione: da `07_` in poi.
