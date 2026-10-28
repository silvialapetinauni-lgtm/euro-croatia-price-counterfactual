# Fase 3, step 3.0 — Diagnostica della rotazione di Bai e Ng (28 ottobre 2026)

Script: [`R/fase3_stime/13_diagnostica_rho.R`](../../R/fase3_stime/13_diagnostica_rho.R). Output:
`output/fase3_stime/diagnostica_rho.csv`. Regola fissata il 28 ottobre 2026 prima di qualsiasi stima
(`docs/scelte_cv.md`, sezione 2; memorandum v2.15, Sez. 9.4; tag `scelte-congelate-2026-10-28`).

**È il primo passo della Fase 3, fatto prima di qualsiasi stima sulla Croazia.** Lo script usa le serie
croate solo sul pre (troncate a dicembre 2022 subito dopo la lettura) e calcola soltanto la rotazione tra
le due PCA: nessun controfattuale, nessun effetto, nessuna quantità croata dopo dicembre 2022.

## Cosa si calcola

- **PCA tall:** solo i controlli (325 serie delle divisioni), gennaio 2005 – dicembre 2025, file `destag`
  (12 medie stagionali e, nella versione std, standardizzazione su tutto il periodo, come nella CV).
- **PCA wide:** controlli + serie croata, solo gennaio 2005 – dicembre 2022 (216 mesi). Croazia trattata
  come nella CV (scelta 1 di Bai e Ng): `hr_destag_2blocchi`, standardizzata con media e sd del pre nella
  versione std, solo centrata nella nostd; per `CP111` gennaio 2017 è una cella mancante.
- **k = 2.** Correlazioni canoniche ρ₁ ≥ ρ₂ tra i due fattori tall e i due wide sui mesi pre; R² (non
  centrato) della rotazione per fattore (caricamenti dei controlli tall regrediti su quelli wide).

## Risultato

| Serie | Versione | Ruolo | ρ₁ | ρ₂ | R² fattore 1 | R² fattore 2 |
|---|---|---|---|---|---|---|
| **`TOTAL`** | **std** | **regola** | **0,999** | **0,998** | **0,975** | **0,973** |
| `TOTAL` | nostd | descrittivo | 0,999 | 0,992 | 0,991 | 0,979 |
| `CP111` | std | descrittivo | 0,999 | 0,998 | 0,973 | 0,971 |
| `CP111` | nostd | descrittivo | 0,999 | 0,992 | 0,991 | 0,978 |

## Decisione applicata

**`TOTAL`, versione standardizzata: ρ₂ = 0,998 ≥ 0,71 → Bai e Ng (k = 2) si usa nel testo come
previsto**, anche come ponte tra Bai e Wang e FarmTreat, con il suo intervallo per l'effetto medio.

Le due PCA vedono gli stessi due fattori: è il caso in cui nella CV Bai e Ng coincideva con Bai e Wang
(ρ₂ in media 0,89 nelle origini fino a giugno 2018), non quello in cui la rotazione falliva (0,05–0,30).
Come previsto nel memorandum, nella stima vera il blocco wide arriva a dicembre 2022 e contiene già il
fattore dell'inflazione 2021–2022, che nelle ultime origini della CV mancava. ρ₂ è anche più alto del
massimo osservato nella CV (0,99).

`CP111` e versione non standardizzata: solo descrittivi (nessuna decisione), tutti con ρ₂ ≥ 0,99.

## Controllo di coerenza

Con la fine del pre fittizia a dicembre 2019 e il blocco tall fino a dicembre 2022 (come l'origine 61
della CV), ricostruiti dai file grezzi con la Croazia troncata a dicembre 2019, la stessa funzione
ritrova le correlazioni di `output/fase2_cv/diagnostica_bai_ng.csv` per quell'origine: **differenza
massima 4·10⁻¹⁶** su ρ₁, ρ₂ e sugli R², per `TOTAL` e `CP111`, nelle due versioni (`TOTAL` std:
ρ₂ = 0,139, il valore della CV). Il controllo è nello script (`stopifnot`).
