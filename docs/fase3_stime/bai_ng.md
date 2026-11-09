# Fase 3, step 3.3 — Bai e Ng (2021)

**Data:** 6 novembre 2026. **Script:** `R/fase3_stime/15_bai_ng.R`. **Scelte:** `docs/scelte_cv.md`,
sezioni 1, 2 e 7 (sezione 7 approvata con la PR #28). Memorandum v2.15, Sez. 9.4, 9.5, 9.9.

**Questo report riporta solo i numeri, senza interpretazione**: la lettura si fa insieme quando ci sono
tutti i metodi.

Specificazione: controlli delle divisioni (325 serie, file `destag`), k = 2. Blocco tall: solo i
controlli, gennaio 2005 – dicembre 2025 (252 mesi); blocco wide: controlli + Croazia, gennaio 2005 –
dicembre 2022 (216 mesi). Post gennaio 2023 – dicembre 2025 (36 mesi). Le tre scelte della CV: Croazia
trattata come i controlli nella PCA wide (poi in punti percentuali), gennaio 2017 di `CP111` come cella
mancante, costante con residuo croato pre a media zero. **Principale: tall-wide con ristima (una sola
iterazione); accanto il tall-wide semplice.** `TOTAL` std (principale) e nostd (confronto). θₜ =
osservato − controfattuale, in punti percentuali al mese. **Non si calcola l'effetto cumulato**; niente
intervalli mese per mese.

Varianza dell'effetto medio (sezione 7.2): V = (1/T₀) c̄′Q⁻¹ΦQ⁻¹c̄ + (1/T₁) Ω_ε, c_t = (1, F_t′)′ nella base
del controfattuale di ciascuna versione, Q e Φ (Newey–West di c_t ε̂_t) sui 216 mesi del pre, Ω_ε varianza
di lungo periodo HAC dei residui croati del pre; Bartlett, L = 4, senza correzione per i gradi di libertà.

Output: `output/fase3_stime/bai_ng_mensile.csv` (θₜ), `bai_ng_sintesi.csv` (effetto medio, gennaio
2023, robustezze), `bai_ng_rotazione.csv`, `controlli_15_bai_ng.txt`.

## 1. Controlli prima delle stime

| Controllo | Esito |
|---|---|
| **A. Data finta** (fine del pre a dicembre 2019, dati come all'origine 61 della CV): previsioni `BaiNg_tw` e `BaiNg_ristima` contro `previsioni_cv.rds` | differenza massima 1,4e-15 (`TOTAL` e `CP111`, std e nostd): **OK** |
| A. Data finta: variante a proiezione ai gruppi (k = 14) contro la PCR della CV (k = 14) | differenza 0: **OK** |
| **B. Dati croati dopo dicembre 2022 sostituiti da numeri casuali**: controfattuali tall-wide, ristima, proiezione e varianza dell'effetto medio | differenza 0 (`TOTAL` e `CP111`, std e nostd): **OK** |
| **C. Proiezione (divisioni, k = 2) = Bai e Wang pre dello step 3.1**: ricalcolo con OLS | differenza massima 6,7e-16: **OK** |
| C. Contro `bai_wang_mensile.csv` (`TOTAL`, 36 mesi, 6 decimali) e `bai_wang_sintesi.csv` (`CP111`, gennaio 2023, 4 decimali) | 4,6e-7 e 4,3e-5 (arrotondamento dei file): **OK** |
| D. Controfattuale = c_t′ coefficienti nella base di ciascuna versione | 2,2e-16: **OK** |
| E. ρ₁, ρ₂, R² contro `diagnostica_rho.csv` (step 3.0, 4 decimali) | 4,2e-5: **OK** |
| F. (1/T₀) c̄′Q⁻¹ΦQ⁻¹c̄ = sandwich HAC dei coefficienti su (1, F_t) nel pre; media dei residui croati del pre | 6,5e-19; 8,7e-18: **OK** |
| G. Proiezione ai gruppi (k = 14) = PCR (OLS su costante e 14 fattori, pre), stima vera | 1,6e-15: **OK** |

## 2. Rotazione (step 3.0, ricalcolata)

| Serie | Versione | ρ₁ | ρ₂ | R² fattore 1 | R² fattore 2 |
|---|---|---|---|---|---|
| **`TOTAL`** | **std** | **0,999** | **0,998** | **0,975** | **0,973** |
| `TOTAL` | nostd | 0,999 | 0,992 | 0,991 | 0,979 |
| `CP111` | std | 0,999 | 0,998 | 0,973 | 0,971 |
| `CP111` | nostd | 0,999 | 0,992 | 0,991 | 0,978 |

## 3. Effetto medio sui 36 mesi (`TOTAL`)

Intervallo al 95% con la normale (± 1,96 errori standard); p-value a due code.

| Versione | Metodo | Stima | Errore standard | IC 95% | z | p-value | Termine del caricamento | Termine del rumore |
|---|---|---|---|---|---|---|---|---|
| **std** | **ristima** | **0,113** | **0,047** | **[0,021; 0,205]** | **2,42** | **0,016** | 0,00072 | 0,00148 |
| std | tall-wide | 0,115 | 0,048 | [0,020; 0,209] | 2,38 | 0,017 | 0,00077 | 0,00155 |
| nostd | ristima | 0,198 | 0,109 | [−0,016; 0,412] | 1,81 | 0,070 | 0,00171 | 0,01024 |
| nostd | tall-wide | 0,197 | 0,109 | [−0,017; 0,411] | 1,80 | 0,071 | 0,00170 | 0,01024 |

Termine del rumore = Ω_ε / 36. Ω_ε (varianza di lungo periodo dei residui croati del pre) e, tra
parentesi, la varianza semplice σ̂² degli stessi residui: std ristima 0,0532 (0,0653), std tall-wide
0,0560 (0,0681), nostd ristima 0,368 (0,144), nostd tall-wide 0,369 (0,144).

## 4. Gennaio 2023: solo confronto descrittivo (nessun test)

Osservato − controfattuale a gennaio 2023, punti percentuali. Proiezione = Bai e Wang pre (controllo C).

| Serie | Versione | Osservato | Controfattuale ristima | Effetto ristima | Controfattuale tall-wide | Effetto tall-wide | Effetto proiezione |
|---|---|---|---|---|---|---|---|
| `TOTAL` | std | 0,406 | 0,821 | −0,416 | 0,809 | −0,403 | −0,409 |
| `TOTAL` | nostd | 0,406 | −0,038 | 0,444 | −0,036 | 0,441 | 0,443 |
| `CP111` | std | 3,090 | 1,203 | 1,888 | 1,170 | 1,921 | 1,901 |
| `CP111` | nostd | 3,090 | 0,057 | 3,033 | 0,067 | 3,023 | 3,034 |

## 5. Robustezze in appendice (`TOTAL`, solo stime puntuali)

Senza errori standard né intervalli: si leggono solo segno e ordine di grandezza (`scelte_cv.md`,
sezione 1).

| Versione | Gruppi, k = 3, ristima | Gruppi, k = 3, tall-wide | Gruppi, k = 14, proiezione | PCR, gruppi, k = 14 |
|---|---|---|---|---|
| std | 0,010 | 0,013 | 0,222 | 0,222 |
| nostd | 0,193 | 0,193 | 0,219 | 0,219 |

Effetto medio sui 36 mesi. La proiezione ai gruppi con k = 14 coincide con la PCR (differenza massima
1,6e-15 sul controfattuale). Rotazione ai gruppi con k = 3: std ρ₁ = 0,999, ρ₂ = 0,971, R² per fattore
0,957 / 0,778 / 0,887; nostd ρ₁ = 0,999, ρ₂ = 0,997, R² 0,949 / 0,896 / 0,991 (`bai_ng_rotazione.csv`).

## 6. θₜ mese per mese (`TOTAL`)

Valori con più cifre in `bai_ng_mensile.csv`.

### Versione std

| Mese | Osservato | Controfattuale ristima | θₜ ristima | Controfattuale tall-wide | θₜ tall-wide |
|---|---|---|---|---|---|
| 2023-01 | 0,406 | 0,821 | −0,416 | 0,809 | −0,403 |
| 2023-02 | 0,183 | 0,592 | −0,409 | 0,582 | −0,399 |
| 2023-03 | 0,193 | 0,270 | −0,078 | 0,264 | −0,071 |
| 2023-04 | 0,426 | 0,229 | 0,197 | 0,225 | 0,201 |
| 2023-05 | 0,263 | −0,073 | 0,337 | −0,075 | 0,338 |
| 2023-06 | 1,114 | 0,155 | 0,959 | 0,152 | 0,962 |
| 2023-07 | 0,801 | 0,193 | 0,608 | 0,190 | 0,611 |
| 2023-08 | 0,479 | 0,321 | 0,158 | 0,320 | 0,160 |
| 2023-09 | −0,613 | 0,149 | −0,762 | 0,148 | −0,761 |
| 2023-10 | 0,116 | −0,088 | 0,203 | −0,087 | 0,203 |
| 2023-11 | −0,265 | −0,230 | −0,034 | −0,228 | −0,036 |
| 2023-12 | 0,014 | −0,074 | 0,088 | −0,073 | 0,087 |
| 2024-01 | −0,143 | 0,101 | −0,244 | 0,098 | −0,241 |
| 2024-02 | 0,203 | 0,212 | −0,009 | 0,211 | −0,008 |
| 2024-03 | 0,250 | −0,090 | 0,339 | −0,089 | 0,338 |
| 2024-04 | 0,279 | 0,098 | 0,181 | 0,096 | 0,183 |
| 2024-05 | −0,097 | −0,111 | 0,014 | −0,110 | 0,013 |
| 2024-06 | 0,291 | −0,089 | 0,380 | −0,089 | 0,380 |
| 2024-07 | 0,681 | 0,300 | 0,381 | 0,297 | 0,384 |
| 2024-08 | 0,103 | −0,085 | 0,188 | −0,084 | 0,188 |
| 2024-09 | −0,511 | −0,253 | −0,258 | −0,252 | −0,259 |
| 2024-10 | 0,591 | 0,124 | 0,467 | 0,123 | 0,469 |
| 2024-11 | 0,162 | −0,029 | 0,192 | −0,029 | 0,191 |
| 2024-12 | 0,498 | 0,141 | 0,357 | 0,141 | 0,358 |
| 2025-01 | 0,382 | 0,366 | 0,016 | 0,362 | 0,021 |
| 2025-02 | −0,088 | 0,071 | −0,159 | 0,070 | −0,158 |
| 2025-03 | −0,208 | −0,190 | −0,018 | −0,190 | −0,018 |
| 2025-04 | −0,005 | −0,008 | 0,003 | −0,008 | 0,004 |
| 2025-05 | 0,238 | −0,157 | 0,395 | −0,157 | 0,395 |
| 2025-06 | 0,308 | 0,126 | 0,182 | 0,124 | 0,184 |
| 2025-07 | 0,876 | 0,262 | 0,615 | 0,258 | 0,619 |
| 2025-08 | 0,197 | 0,071 | 0,126 | 0,070 | 0,127 |
| 2025-09 | −0,536 | −0,158 | −0,377 | −0,157 | −0,379 |
| 2025-10 | 0,006 | 0,010 | −0,004 | 0,010 | −0,004 |
| 2025-11 | 0,449 | −0,073 | 0,523 | −0,071 | 0,521 |
| 2025-12 | −0,022 | 0,042 | −0,064 | 0,042 | −0,064 |

### Versione nostd

| Mese | Osservato | Controfattuale ristima | θₜ ristima | Controfattuale tall-wide | θₜ tall-wide |
|---|---|---|---|---|---|
| 2023-01 | 0,406 | −0,038 | 0,444 | −0,036 | 0,441 |
| 2023-02 | 0,183 | 0,017 | 0,167 | 0,018 | 0,166 |
| 2023-03 | 0,193 | −0,002 | 0,195 | 0,001 | 0,192 |
| 2023-04 | 0,426 | 0,000 | 0,426 | −0,001 | 0,428 |
| 2023-05 | 0,263 | −0,004 | 0,267 | −0,002 | 0,265 |
| 2023-06 | 1,114 | 0,000 | 1,114 | −0,001 | 1,115 |
| 2023-07 | 0,801 | −0,007 | 0,808 | −0,015 | 0,816 |
| 2023-08 | 0,479 | 0,009 | 0,471 | 0,009 | 0,470 |
| 2023-09 | −0,613 | −0,009 | −0,604 | 0,001 | −0,614 |
| 2023-10 | 0,116 | −0,004 | 0,120 | −0,003 | 0,119 |
| 2023-11 | −0,265 | 0,003 | −0,268 | 0,005 | −0,270 |
| 2023-12 | 0,014 | −0,004 | 0,018 | −0,005 | 0,019 |
| 2024-01 | −0,143 | −0,040 | −0,104 | −0,037 | −0,106 |
| 2024-02 | 0,203 | 0,023 | 0,180 | 0,022 | 0,181 |
| 2024-03 | 0,250 | 0,010 | 0,239 | 0,012 | 0,237 |
| 2024-04 | 0,279 | 0,000 | 0,279 | −0,002 | 0,280 |
| 2024-05 | −0,097 | −0,000 | −0,097 | 0,002 | −0,099 |
| 2024-06 | 0,291 | −0,005 | 0,296 | −0,005 | 0,296 |
| 2024-07 | 0,681 | −0,007 | 0,688 | −0,014 | 0,695 |
| 2024-08 | 0,103 | 0,001 | 0,103 | 0,004 | 0,100 |
| 2024-09 | −0,511 | −0,028 | −0,483 | −0,014 | −0,497 |
| 2024-10 | 0,591 | 0,000 | 0,591 | −0,001 | 0,592 |
| 2024-11 | 0,162 | 0,002 | 0,161 | 0,004 | 0,159 |
| 2024-12 | 0,498 | 0,003 | 0,496 | −0,001 | 0,499 |
| 2025-01 | 0,382 | −0,012 | 0,394 | −0,014 | 0,397 |
| 2025-02 | −0,088 | −0,003 | −0,085 | 0,001 | −0,089 |
| 2025-03 | −0,208 | 0,009 | −0,217 | 0,010 | −0,218 |
| 2025-04 | −0,005 | 0,000 | −0,005 | −0,001 | −0,004 |
| 2025-05 | 0,238 | −0,001 | 0,239 | 0,002 | 0,236 |
| 2025-06 | 0,308 | −0,003 | 0,312 | −0,005 | 0,314 |
| 2025-07 | 0,876 | −0,004 | 0,880 | −0,009 | 0,885 |
| 2025-08 | 0,197 | 0,006 | 0,191 | 0,007 | 0,189 |
| 2025-09 | −0,536 | −0,006 | −0,530 | 0,001 | −0,537 |
| 2025-10 | 0,006 | −0,003 | 0,009 | −0,006 | 0,012 |
| 2025-11 | 0,449 | 0,006 | 0,443 | 0,007 | 0,442 |
| 2025-12 | −0,022 | −0,004 | −0,018 | −0,006 | −0,016 |
