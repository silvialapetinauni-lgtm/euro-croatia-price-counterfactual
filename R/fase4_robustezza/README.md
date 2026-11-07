# Fase 4 — Placebo e robustezza

Scelte: `docs/scelte_cv.md`, sezione 9 (placebo nel tempo, decisa il 7 novembre 2026 prima delle stime).
Decisioni del 7 novembre 2026:
- un solo placebo nel tempo, a gennaio 2017 con 36 mesi di post (non i due a 24 mesi del memorandum);
- placebo nello spazio solo con FarmTreat su `TOTAL`;
- **nessuna robustezza nuova**: come robustezze si riportano quelle già ottenute nella Fase 3;
- nessuna stima per i limiti (classi, Norvegia e Svizzera, COVID, tetti ai prezzi, ecc.).

Output: `output/fase4_robustezza/`. Report: `docs/fase4/`.

## Script

| Script | Cosa fa | Output |
|---|---|---|
| `21_placebo_tempo.R` | step 4.1: placebo nel tempo, data finta gennaio 2017, post finto gennaio 2017 – dicembre 2019, nessun dato dopo dicembre 2019; `TOTAL` std. Dati come all'origine di dicembre 2016 della CV. FarmTreat (k = 14): impatto (t e p con gli errori della CV senza quell'origine, n = 60), cumulato a 12 e 36 mesi ed effetto medio con i 109 blocchi del pre finto. Bai e Wang: impatto ed effetto medio con IC HAC. OLS: impatto. Bai e Ng solo descrittivo (ρ₂ = 0,683 < 0,71). Funzioni prese da 14 e 18 senza riscriverle. Controlli: previsioni = CV, Croazia vera = CV, dati tagliati, 109 blocchi; se uno fallisce si ferma | `output/fase4_robustezza/placebo_tempo_{sintesi,mensile}.csv`, `controlli_21_placebo_tempo.txt`; report in `docs/fase4/placebo_tempo.md` |

## Formato dei file di `21_placebo_tempo.R`

Punti percentuali, arrotondati a 6 decimali.

**`placebo_tempo_sintesi.csv`**: una riga per metodo × quantità. `metodo`; `quantita` (`impatto_gen2017`,
`cumulato_dic2017`, `cumulato_dic2019`, `effetto_medio_36_mesi`); `stima` (placebo); `stima_vera_fase3`
(la stessa quantità sul post vero, gennaio 2023 – dicembre 2025, per il confronto); `rmse_cv_h1`, `soglia`,
`t`, `n_errori_cv` (solo impatto); `p_value`; `banda_inf`, `banda_sup` (blocchi o IC al 95%); `metodo_p`;
`nessun_effetto` (`si` / `no` secondo la sezione 9 di `scelte_cv.md`; vuoto per Bai e Ng, descrittivo).

**`placebo_tempo_mensile.csv`**: FarmTreat, 36 righe (gennaio 2017 – dicembre 2019): `osservato`,
`controfattuale`, `effetto`, `banda_inf`, `banda_sup` (mensile), `cumulato`, `cum_banda_inf`,
`cum_banda_sup`, `cum_p_blocchi`.
