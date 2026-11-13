# Fase 4, step 4.1: placebo nel tempo

Script: `R/fase4_robustezza/21_placebo_tempo.R`. Regola: `docs/scelte_cv.md`, sezione 9, scritta e
committata prima di stimare il placebo. Output: `output/fase4_robustezza/placebo_tempo_{sintesi,mensile}.csv`,
`controlli_21_placebo_tempo.txt`.

## Cosa si fa

Si finge che l'euro arrivi a **gennaio 2017**. Il pre va da gennaio 2005 a dicembre 2016 (144 mesi), il post
finto da gennaio 2017 a dicembre 2019 (36 mesi), e non si usa nessun dato dopo dicembre 2019. I dati sono
trattati come all'origine di dicembre 2016 della CV. Solo `TOTAL`, versione std. Metodi e inferenza sono
quelli della Fase 3; per il cumulato di FarmTreat i blocchi sono 109 (144 − 36 + 1). Bai e Ng resta solo
descrittivo, perché ρ₂ all'origine di dicembre 2016 vale 0,683 < 0,71 (regola della sezione 2).

## Controlli

| Controllo | Esito |
|---|---|
| Previsioni di FarmTreat e controfattuale pre di Bai e Wang = CV all'origine di dicembre 2016 | OK (differenza ≤ 1·10⁻¹⁴) |
| Croazia "vera" del post finto = "vero" della CV | OK (identica) |
| Nessun dato dopo dicembre 2019 (180 righe) | OK |
| 109 blocchi × 36 mesi; 60 errori della CV per metodo (senza l'origine di dicembre 2016); ρ₂ = 0,683 | OK |

Il lasso di FarmTreat sul pre finto seleziona una serie (`ES_CP073`).

## Risultati (placebo; tra parentesi la stessa quantità sul post vero)

| Metodo | Quantità | Placebo | Inferenza | Nessun effetto trovato | Stima vera (Fase 3) |
|---|---|---|---|---|---|
| FarmTreat | impatto a gennaio 2017 | −0,433 | t = −1,85; p = 0,098 | sì | 0,413 |
| Bai e Wang | impatto a gennaio 2017 | 0,073 | t = 0,31; p = 0,754 | sì | −0,409 |
| Benchmark OLS | impatto a gennaio 2017 | −0,141 | t = −0,53; p = 0,623 | sì | −0,218 |
| FarmTreat | cumulato a dicembre 2017 | 0,003 | banda [−1,69; 1,70]; p = 1,000 | sì | 2,170 |
| FarmTreat | cumulato a dicembre 2019 | −0,193 | banda [−1,92; 2,60]; p = 0,882 | sì | 7,948 |
| FarmTreat | effetto medio, 36 mesi | −0,005 | banda [−0,053; 0,072]; p = 0,882 | sì | 0,221 |
| Bai e Wang | effetto medio, 36 mesi | 0,099 | IC [0,031; 0,167]; p = 0,004 | **no** | 0,113 |
| Bai e Ng (ristima) | effetto medio, 36 mesi | 0,099 | descrittivo | — | 0,113 |
| Bai e Ng (ristima) | impatto a gennaio 2017 | 0,067 | descrittivo | — | −0,416 |

Impatto e cumulati sono in punti sul livello dei prezzi; l'effetto medio è in punti al mese.

- **FarmTreat:** nessun effetto trovato su nessuna quantità. Il cumulato resta vicino a zero per tutti i 36
  mesi (−0,19 a dicembre 2019).
- **Bai e Wang:** trova un effetto medio significativo nel periodo senza euro (0,099 al mese, p = 0,004),
  di grandezza simile a quello vero (0,113). Bai e Ng, descrittivo, dà lo stesso valore (0,099). Per la
  regola della sezione 9 il dato si riporta accanto all'effetto medio vero di Bai e Wang e Bai e Ng; non
  cambia nessuna stima né scelta della Fase 3.
- **Impatto a gennaio 2017:** nessun metodo trova un effetto significativo. Vale l'avvertenza della sezione 9
  sull'IVA dei ristoranti di gennaio 2017.
