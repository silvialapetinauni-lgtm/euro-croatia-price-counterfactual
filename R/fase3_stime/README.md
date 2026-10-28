# Fase 3 — Stime principali

Qui vanno gli script delle stime: Bai e Wang (PCA sui controlli, k con Bai e Ng),
FarmTreat (fattori + lasso), benchmark a bassa dimensione, effetti cumulati sul livello.

Input: `data/processed/` (controlli `*_destag_std` / `*_destag_nostd`,
`hr_destag_2blocchi`, `benchmark_*_destag`, `hr_medie_stagionali_2blocchi` per tornare ai livelli).
Output: `output/fase3_stime/`.

## Script

| Script | Cosa fa | Output |
|---|---|---|
| `13_diagnostica_rho.R` | step 3.0, primo passo della Fase 3: diagnostica della rotazione di Bai e Ng (correlazioni canoniche ρ₁, ρ₂ e R² della rotazione tra PCA tall 2005–2025 e wide 2005–2022, k = 2) e regola ρ₂ ≥ 0,71 su `TOTAL` std. Usa la Croazia solo sul pre; controllo di coerenza con la CV (origine di dicembre 2019) | `output/fase3_stime/diagnostica_rho.csv`; report in `docs/fase3/diagnostica_rho.md` |

Correzioni di bug durante la Fase 3: `docs/fase3/registro_modifiche.md`.

