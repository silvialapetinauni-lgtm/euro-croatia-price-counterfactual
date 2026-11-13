# Fase 4 — Placebo e robustezza

Scelte: `docs/scelte_cv.md`, sezione 9 (placebo nel tempo, decisa il 7 novembre 2026 prima delle stime).
Decisioni del 7 novembre 2026:
- un solo placebo nel tempo, a gennaio 2017 con 36 mesi di post (non i due a 24 mesi del memorandum);
- placebo nello spazio solo con FarmTreat su `TOTAL`;
- **nessuna robustezza nuova**: come robustezze si riportano quelle già ottenute nella Fase 3;
- nessuna stima per i limiti (classi, Norvegia e Svizzera, COVID, tetti ai prezzi, ecc.).

Output: `output/fase4_robustezza/`. Report: `docs/fase4_robustezza/`.

**Stato: Fase 4 chiusa** (PR #39–#40). Placebo nello spazio sull'impatto di `CP111` (`23_placebo_spazio_cp111.R`):
**usato nel paper dal 9 novembre 2026**, come controllo del risultato su `CP111` e non come test; la regola è stata scritta prima di stimarlo, ma la decisione di farlo è arrivata dopo aver visto i risultati di `TOTAL` e quella di usarlo dopo aver visto il suo risultato: si legge come controllo del risultato su `CP111`, non come test, e nel paper lo si dichiara
(`scelte_cv.md`, sezione 11).

## Script

| Script | Cosa fa | Output |
|---|---|---|
| `21_placebo_tempo.R` | step 4.1: placebo nel tempo, data finta gennaio 2017 (`placebo_dates` in `R/config.R`), post finto gennaio 2017 – dicembre 2019, nessun dato dopo dicembre 2019; `TOTAL` std. Dati come all'origine di dicembre 2016 della CV. FarmTreat (k = 14): impatto (t e p con gli errori della CV senza quell'origine, n = 60), cumulato a 12 e 36 mesi ed effetto medio con i 109 blocchi del pre finto. Bai e Wang: impatto ed effetto medio con IC HAC. OLS: impatto. Bai e Ng solo descrittivo (ρ₂ = 0,683 < 0,71). Funzioni prese da 14 e 18 senza riscriverle. Controlli: previsioni = CV, Croazia vera = CV, dati tagliati, 109 blocchi; se uno fallisce si ferma | `output/fase4_robustezza/placebo_tempo_{sintesi,mensile}.csv`, `controlli_21_placebo_tempo.txt`; report in `docs/fase4_robustezza/placebo_tempo.md` |
| `22_placebo_spazio.R` | step 4.2: placebo nello spazio con FarmTreat (k = 14, std) su `TOTAL`, regola nella sezione 10 di `scelte_cv.md`. I 14 paesi del pool nell'UE da prima del 2004 fanno a turno il finto trattato a gennaio 2023: `TOTAL` del paese destagionalizzata con un set di medie del pre; controlli = pannello dei gruppi della stima vera senza le serie del paese (la Croazia mai tra i controlli). Statistica: RMSE post / RMSE pre; posizione della Croazia tra 15. Impatto e cumulato descrittivi. Controlli: Croazia = Fase 3, serie tolte, destagionalizzazione; se uno fallisce si ferma | `output/fase4_robustezza/placebo_spazio_{sintesi,mensile}.csv`, `figure/placebo_spazio.png`, `controlli_22_placebo_spazio.txt`; report in `docs/fase4_robustezza/placebo_spazio.md` |
| `23_placebo_spazio_cp111.R` | step 4.2b, **usato come controllo** dal 9 novembre 2026 (sezione 11 di `scelte_cv.md`; fatto dopo aver visto i risultati di `TOTAL`, usato dopo aver visto il suo): placebo nello spazio sull'impatto di `CP111` con FarmTreat, stessi 14 paesi e stessi controlli dello script 22. Statistica: \|impatto di gennaio 2023\| / RMSE pre; posizione della Croazia tra 15 | `output/fase4_robustezza/placebo_spazio_cp111_sintesi.csv`, `figure/placebo_spazio_cp111.png`, `controlli_23_placebo_spazio_cp111.txt`; nota in `docs/fase4_robustezza/placebo_spazio_cp111.md` |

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

## Formato dei file di `22_placebo_spazio.R`

**`placebo_spazio_sintesi.csv`**: una riga per unità (la Croazia e i 14 paesi), in ordine di posizione.
`unita` (codice del paese, `HR` = Croazia); `rmse_pre` (radice della media dei residui al quadrato sui 216
mesi del pre); `rmse_post` (radice della media degli effetti mensili al quadrato sui 36 mesi del post);
`rapporto` (`rmse_post / rmse_pre`, la statistica letta); `impatto_gen2023`, `cumulato_dic2025`
(descrittivi, punti sul livello); `n_lasso` (serie scelte dal lasso); `posizione` (1 = rapporto più
grande); `p_croazia` (solo nella riga `HR`: (1 + #placebo con rapporto ≥ Croazia) / 15).

**`placebo_spazio_mensile.csv`**: una riga per unità × mese del post (15 × 36): `unita`, `mese`, `h`,
`effetto` (mensile), `cumulato`.

## Formato di `placebo_spazio_cp111_sintesi.csv` (`23_placebo_spazio_cp111.R`)

Una riga per unità (Croazia e 14 paesi), in ordine di posizione: `unita`, `impatto_gen2023` (punti sul
livello, descrittivo), `rmse_pre` (Croazia: pre senza gennaio 2017), `impatto_normalizzato`
(\|impatto\| / `rmse_pre`, la statistica letta), `n_lasso`, `posizione`, `p_croazia` (solo `HR`).

