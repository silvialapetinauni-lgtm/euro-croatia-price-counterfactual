# Fase 3, step 3.2 — FarmTreat su `TOTAL`

**Data:** 31 ottobre 2026. **Script:** `R/fase3_stime/15_farmtreat.R` (pochi secondi). **Scelte:**
`docs/scelte_cv.md`, sezioni 1, 4, 5 e 7. Memorandum v2.15, Sez. 9.3 e 9.10.

**Questo report riporta solo i numeri, senza interpretazione**: la lettura si fa insieme quando ci sono
tutti i metodi.

Specificazione: controlli ai gruppi (1.113 serie, file `destag`), PCA su gennaio 2005 – dicembre 2025,
**k = 14** (std, principale) e **k = 21** (nostd, confronto); OLS della Croazia (`hr_destag_2blocchi`) sui
fattori nel pre; lasso del residuo croato sui residui idiosincratici dei controlli, penalità dal BIC.
Effetto = osservato − controfattuale, in punti percentuali; cumulato = somma degli effetti mensili, cioè
l'effetto sul livello dei prezzi in punti.

Output in `output/fase3_stime/`: `farmtreat_mensile.csv` (percorso mensile e cumulato con bande),
`farmtreat_sintesi.csv` (impatto, cumulati, effetto medio), `farmtreat_lasso.csv`,
`figure/farmtreat_TOTAL.png`, `controlli_15_farmtreat.txt`.

## 1. Controlli

| Controllo | Esito |
|---|---|
| **Data finta** (fine del pre a dicembre 2019, dati come all'origine 61 della CV): previsioni di FarmTreat sui 36 mesi 2020–2022 contro `previsioni_cv.rds` | differenza massima 0 (`TOTAL` e `CP111`, k = 14 std e k = 21 nostd): **OK** |
| Blocchi del pre | 181 finestre di 36 mesi: **OK** |
| RMSE a h = 1 ricalcolato dagli errori della CV = `rmse_cv.csv` | **OK** (61 errori `TOTAL`, 60 `CP111`) |

Scala dei residui dei blocchi (radice della media dei quadrati, `TOTAL` std, sul livello) contro l'RMSE
della CV: h = 1: 0,25 contro 0,24; h = 12: 0,91 contro 0,41; h = 36: 0,97 contro 0,89. I blocchi coprono
2005–2022, la CV solo 2015–2022.

## 2. Lasso sul pre

| Versione | k | Serie selezionate | Coefficiente |
|---|---|---|---|
| std | 14 | 1: `CY_CP072` (Cipro, *Operation of personal transport equipment*) | 0,023 |
| nostd | 21 | nessuna | — |

## 3. Test all'impatto, gennaio 2023 (versione std)

t = effetto / RMSE a h = 1 della CV di FarmTreat; p empirico = (1 + #{|e| ≥ |effetto|}) / (n + 1)
(`scelte_cv.md`, sezioni 4 e 5). La riga di `CP111` serve allo step 3.5.

| Serie | Osservato | Controfattuale | Effetto | RMSE CV h = 1 (errori) | Soglia (1,96 × RMSE) | t | p empirico |
|---|---|---|---|---|---|---|---|
| **`TOTAL`** | 0,406 | −0,007 | **0,413** | 0,239 (61) | 0,468 | 1,73 | 0,113 (= 7/62) |
| `CP111` | 3,090 | 0,271 | 2,819 | 0,334 (60) | 0,654 | 8,44 | 0,016 (= 1/61) |

## 4. Cumulato ed effetto medio (`TOTAL`)

Banda al 95% e p-value dai 181 blocchi del pre (`scelte_cv.md`, sezione 7; minimo p = 1/182 = 0,005).

**Come si scrive il p-value.** I 181 blocchi si sovrappongono: in 216 mesi ci sono solo 6 periodi di 36 mesi
che non si toccano. Un p = 0,005 non va scritto come "p = 0,005", ma come: "il cumulato è più grande di
quello di qualunque periodo di 36 mesi del pre (2005–2022)". Lo stesso vale per le bande vicino al minimo.

| Quantità | Versione | Stima | Banda 95% | p (blocchi) |
|---|---|---|---|---|
| **Cumulato a dicembre 2023** | std | **2,17** | [0,10; 3,84] | 0,027 |
| | nostd | 3,77 | [1,46; 5,76] | 0,005 |
| **Cumulato a dicembre 2025** | std | **7,95** | [5,72; 9,38] | 0,005 |
| | nostd | 7,96 | [5,45; 11,16] | 0,005 |
| Effetto medio sui 36 mesi (= cumulato / 36) | std | 0,221 | [0,159; 0,260] | 0,005 |
| | nostd | 0,221 | [0,152; 0,310] | 0,005 |

Effetto minimo rilevabile della CV (FarmTreat std, memorandum Tabella 27): 0,7 all'impatto, 1,2 a
dicembre 2023, 2,5 a dicembre 2025.

## 5. Percorso mensile (`TOTAL`, std)

![FarmTreat, TOTAL](../../output/fase3_stime/figure/farmtreat_TOTAL.png)

Valori mese per mese, con le bande, in `output/fase3_stime/farmtreat_mensile.csv`. I test mese per mese
non fanno parte dei test decisi: il percorso si legge dal grafico, senza contare i mesi "significativi"
(con 36 mesi al 5% un paio lo sarebbe per caso).
