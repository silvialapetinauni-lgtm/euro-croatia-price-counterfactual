# Fase 3, step 3.4 — Benchmark OLS a bassa dimensione

**Data:** 6 novembre 2026. **Script:** `R/fase3_stime/17_benchmark_ols.R`. **Scelte:** `docs/scelte_cv.md`
(invariate; tag `scelte-congelate-2026-10-28`). Memorandum v2.15, Sez. "Benchmark a bassa dimensione" e
"Impulso a gennaio 2017 per `CP111`"; scaletta, Fase 3, step 3.4.

**Questo report riporta solo i numeri, senza interpretazione**: la lettura si fa insieme quando ci sono
tutti i metodi. **Non** contiene t, p-value né effetti cumulati (step 3.5).

Specificazione: y = serie croata destagionalizzata a due blocchi (`hr_destag_2blocchi`, medie 2013–2022 per
il post), in punti percentuali al mese, mai standardizzata; predittori = costante + la stessa voce nei 25
paesi (`benchmark_TOTAL_destag` per `TOTAL`, `benchmark_CP111_destag` per `CP111`; 12 medie stagionali su
2005–2025, non standardizzati). Niente ritardi, niente vincoli sui β. Per `CP111` gennaio 2017 è escluso
dalla media dei gennaio (già nel file) e nella regressione pre entra un impulso, che nella previsione vale 0:
**memorandum e script 07 coincidono**. Stima sui 216 mesi del pre (gennaio 2005 – dicembre 2022), previsione
dei 36 mesi del post (gennaio 2023 – dicembre 2025). Effetto mese per mese = Croazia vera − previsione OLS.

**Stessa funzione della CV.** Lo script non riscrive l'OLS: prende dal codice dello script 07 la definizione
di `ols_prev` (che sta dentro il ciclo delle origini) e la esegue con o = 216; dati grezzi e trasformazioni
per la data finta (`hr_destag`, `destag_ctrl`, `X_bench`) vengono dalla parte dello script 07 che precede il
ciclo, come nello script 12. Coefficienti e residui per il report vengono dalla stessa regressione
(`lm.fit` sulla stessa matrice), con controllo che ridiano la stessa previsione.

Output: `output/fase3_stime/benchmark_ols_mensile.csv`, `benchmark_ols_coefficienti.csv`,
`benchmark_ols_sintesi.csv`, `controlli_17_benchmark_ols.txt`, `figure/benchmark_ols_TOTAL.png` (formato in
`R/fase3_stime/README.md`).

## 1. Controlli prima delle stime

| Controllo | Esito |
|---|---|
| **A. Data finta** (fine del pre a dicembre 2019, dati trattati come all'origine 61 della CV, Croazia NA dopo l'origine): 36 previsioni contro `OLS_benchmark` di `previsioni_cv.rds` | differenza massima 0 (`TOTAL` e `CP111`, con l'impulso; righe std e nostd, che per l'OLS coincidono): **OK** |
| **B.** `hr_destag_2blocchi` = `hr_destag` dello script 07 con origine a dicembre 2022; `benchmark_*_destag` = `destag_ctrl` dello script 07 su 2005–2025 | differenza massima 0 (entrambe le serie): **OK** |
| **C. Regola d'oro**: post croato sostituito da numeri casuali (i) nel file destag, (ii) nei dati grezzi, con le medie stagionali ricalcolate | previsioni e coefficienti identici (differenza 0); pre destagionalizzato identico: **OK** |
| **D.** Rango pieno, coefficienti senza NA, nessun NA nei 36 mesi di previsione e di effetto, residuo di gennaio 2017 nullo per `CP111`, previsione dai coefficienti = `ols_prev` | **OK** (rango 26 / 27; residuo di gennaio 2017 di `CP111` −8,9e-16) |

I predittori del benchmark usano i 25 paesi anche dopo dicembre 2022 (medie stagionali su 2005–2025 e valori
del post nella previsione), come i controlli negli altri metodi della Fase 3: nessun dato croato del post
entra nella stima.

## 2. Bontà dell'adattamento nel pre

R² e RMSE in campione sui mesi osservati del pre: per `CP111` senza gennaio 2017, che l'impulso toglie dalla
stima.

| Serie | Mesi di stima | Osservazioni per R² e RMSE | Parametri | R² | R² corretto | RMSE pre | sd di y nel pre | Mesi di post | NA nel post |
|---|---|---|---|---|---|---|---|---|---|
| `TOTAL` | 216 | 216 | 26 (costante + 25 paesi) | 0,634 | 0,586 | 0,230 | 0,381 | 36 | 0 |
| `CP111` | 216 | 215 | 27 (+ impulso) | 0,611 | 0,560 | 0,245 | 0,394 | 36 | 0 |

## 3. Coefficienti

OLS sui 216 mesi del pre; niente errori standard (step 3.5).

| Coefficiente | `TOTAL` | `CP111` |
|---|---|---|
| costante | 0,011 | 0,033 |
| AT | 0,223 | 0,068 |
| BE | −0,003 | −0,132 |
| CY | 0,095 | 0,016 |
| CZ | 0,031 | 0,237 |
| DE | 0,024 | −0,117 |
| DK | 0,009 | 0,270 |
| EE | 0,067 | 0,073 |
| EL | −0,049 | 0,086 |
| ES | −0,012 | 0,112 |
| FI | −0,120 | 0,003 |
| FR | −0,030 | 0,130 |
| HU | −0,020 | 0,053 |
| IE | 0,126 | 0,103 |
| IT | −0,005 | 0,185 |
| LT | 0,069 | 0,030 |
| LU | 0,049 | 0,089 |
| LV | −0,015 | −0,041 |
| MT | −0,088 | 0,057 |
| NL | −0,060 | −0,144 |
| PL | 0,138 | 0,108 |
| PT | −0,059 | −0,101 |
| RO | 0,163 | 0,199 |
| SE | 0,093 | 0,038 |
| SI | 0,230 | −0,014 |
| SK | 0,031 | −0,028 |
| imp17 | — | 2,056 |

## 4. Effetto mese per mese

Croazia vera, previsione OLS ed effetto (vera − previsione), punti percentuali al mese.

| Mese | `TOTAL` vera | `TOTAL` previsione | `TOTAL` effetto | `CP111` vera | `CP111` previsione | `CP111` effetto |
|---|---|---|---|---|---|---|
| 2023-01 | 0,406 | 0,623 | −0,218 | 3,090 | 0,654 | 2,436 |
| 2023-02 | 0,183 | 0,439 | −0,255 | −0,141 | 0,803 | −0,944 |
| 2023-03 | 0,193 | 0,210 | −0,017 | 0,303 | 0,555 | −0,251 |
| 2023-04 | 0,426 | 0,240 | 0,187 | 0,853 | 0,514 | 0,339 |
| 2023-05 | 0,263 | −0,108 | 0,371 | 0,681 | 0,640 | 0,041 |
| 2023-06 | 1,114 | 0,368 | 0,746 | 0,843 | 0,387 | 0,456 |
| 2023-07 | 0,801 | 0,073 | 0,727 | 1,001 | 0,157 | 0,844 |
| 2023-08 | 0,479 | 0,327 | 0,152 | 0,524 | 0,222 | 0,303 |
| 2023-09 | −0,613 | 0,219 | −0,832 | 0,117 | 0,441 | −0,324 |
| 2023-10 | 0,116 | 0,069 | 0,046 | 0,234 | 0,172 | 0,062 |
| 2023-11 | −0,265 | −0,235 | −0,030 | 0,316 | 0,156 | 0,161 |
| 2023-12 | 0,014 | −0,135 | 0,149 | 0,930 | 0,354 | 0,576 |
| 2024-01 | −0,143 | −0,106 | −0,037 | 0,463 | 0,692 | −0,229 |
| 2024-02 | 0,203 | 0,143 | 0,060 | 0,376 | 0,319 | 0,057 |
| 2024-03 | 0,250 | −0,172 | 0,421 | 0,368 | −0,019 | 0,387 |
| 2024-04 | 0,279 | 0,040 | 0,238 | 0,331 | 0,223 | 0,107 |
| 2024-05 | −0,097 | −0,175 | 0,078 | 0,530 | 0,084 | 0,446 |
| 2024-06 | 0,291 | −0,168 | 0,459 | 0,563 | 0,128 | 0,435 |
| 2024-07 | 0,681 | 0,225 | 0,455 | 0,652 | 0,121 | 0,532 |
| 2024-08 | 0,103 | −0,075 | 0,178 | 0,399 | −0,071 | 0,470 |
| 2024-09 | −0,511 | −0,315 | −0,196 | 0,652 | 0,008 | 0,643 |
| 2024-10 | 0,591 | −0,007 | 0,598 | 0,307 | −0,260 | 0,567 |
| 2024-11 | 0,162 | 0,285 | −0,122 | 0,323 | 0,088 | 0,235 |
| 2024-12 | 0,498 | 0,182 | 0,317 | 0,299 | 0,094 | 0,205 |
| 2025-01 | 0,382 | 0,546 | −0,164 | 0,323 | −0,068 | 0,392 |
| 2025-02 | −0,088 | 0,079 | −0,166 | 0,311 | 0,307 | 0,004 |
| 2025-03 | −0,208 | −0,254 | 0,045 | 0,222 | 0,157 | 0,065 |
| 2025-04 | −0,005 | −0,136 | 0,131 | 0,036 | 0,123 | −0,087 |
| 2025-05 | 0,238 | −0,366 | 0,604 | 0,411 | −0,143 | 0,554 |
| 2025-06 | 0,308 | 0,230 | 0,078 | 0,345 | 0,259 | 0,087 |
| 2025-07 | 0,876 | 0,467 | 0,410 | −0,071 | 0,186 | −0,258 |
| 2025-08 | 0,197 | 0,381 | −0,185 | 0,577 | 0,863 | −0,286 |
| 2025-09 | −0,536 | −0,246 | −0,290 | −0,211 | 0,253 | −0,463 |
| 2025-10 | 0,006 | 0,121 | −0,115 | 0,106 | 0,109 | −0,003 |
| 2025-11 | 0,449 | 0,048 | 0,402 | 0,360 | 0,165 | 0,194 |
| 2025-12 | −0,022 | −0,005 | −0,017 | 0,178 | 0,018 | 0,160 |

Figura: `output/fase3_stime/figure/benchmark_ols_TOTAL.png` (`TOTAL` dal 2020: Croazia vera, valore stimato
dal benchmark nel pre, controfattuale nel post).
