# Fase 3, step 3.5: i tre numeri di sintesi

Script: `R/fase3_stime/19_tre_numeri.R`. Output: `output/fase3_stime/tre_numeri_sintesi.csv`,
`tre_numeri_cumulati.csv`, `controlli_19_tre_numeri.txt` (formato nel README di `R/fase3_stime/`).
Scelte seguite: `docs/scelte_cv.md`, sezioni 1, 2, 4, 5, 7 e 8; memorandum v2.15, Sez. 9 ("Esiti croati",
"Dall'effetto sull'inflazione all'effetto sul livello"); scaletta, step 3.5. Nessuna scelta cambiata.

**Stato.** In questo ambiente R non è installato: lo script è scritto ma **non ancora eseguito**, e i file
di output non ci sono ancora. I numeri qui sotto vengono da un controllo indipendente fatto sugli stessi
CSV di input (Python, fuori dal repository) e lo script li deve ritrovare: lo verifica da solo con i
controlli 4 e 5. Fa eccezione il percorso di `CP111`, che si ottiene solo eseguendo lo script.

## Cosa si fa

Versione std, punti percentuali sul livello dei prezzi. Non si fanno stime nuove per `TOTAL`: i numeri
vengono dagli output degli step 3.1–3.4 e dagli errori della CV a h = 1 (`output/fase2_cv/errori_cv.csv`,
script 08).

- **Impatto a gennaio 2023** (`TOTAL` e `CP111`): effetto di FarmTreat (k = 14) dallo step 3.2;
  t = effetto / RMSE a h = 1 della CV del metodo; p empirico = (1 + #{|e| ≥ |effetto|}) / (n + 1).
  Robustezza: benchmark OLS (3.4) e Bai e Wang pre (3.1), ciascuno con i suoi errori della CV. Per
  `TOTAL`, Bai e Ng (ristima e tall-wide, 3.3) solo come confronto: l'effetto, senza t né p.
- **Cumulato a dicembre 2023 e 2025** (`TOTAL`, FarmTreat): somma degli effetti mensili, con la banda al 95%
  e il p dei 181 blocchi di 36 mesi di residui del pre, già calcolati da `18_farmtreat.R`.
- **Effetto medio sui 36 mesi** di Bai e Wang e Bai e Ng, con l'intervallo prodotto da 3.1 e 3.3. Non si
  usano per il cumulato.
- **`CP111`, cumulato** (appendice, solo descrittivo): `18_farmtreat.R` salva solo l'impatto, quindi lo
  script 19 ricalcola il percorso di FarmTreat con la stessa funzione e gli stessi dati dello script 18,
  presi dal suo codice e non riscritti. Controlla poi che gennaio 2023 coincida con l'impatto già salvato.
  Niente bande, niente p.

Lo step 3.2 (FarmTreat, branch `claude/happy-clarke-unoeti`, mai unito) è stato portato su questo branch
senza essere rieseguito e rinominato in `18_farmtreat.R` (vedi `registro_modifiche.md`). La sezione 8 di
`scelte_cv.md` (inferenza a blocchi) è **ancora da approvare dal gruppo**, e i cumulati la usano.

## Controlli

| # | Controllo | Esito (verifica indipendente) |
|---|---|---|
| 1 | Errori della CV a h = 1: 61 per `TOTAL`; per `CP111` 61 − 1 = 60 (esclusa solo l'origine di dicembre 2016, con h = 1 a gennaio 2017), per tutti e tre i metodi | OK: i denominatori sono 62 e 61, come in scaletta |
| 2 | RMSE ricalcolato dagli errori = `rmse_cv.csv` | OK, uguale alla sesta cifra |
| 3 | Soglie 1,96 × RMSE = scaletta, entro 0,006 | OK: 0,468 / 0,515 / **0,455** (`TOTAL`); 0,654 / 0,718 / 0,658 (`CP111`) |
| 4 | t e p all'impatto = quelli già salvati da 18 (FarmTreat) e 14 (Bai e Wang) | OK |
| 5 | Cumulato di FarmTreat = somma degli effetti mensili (max differenza 3·10⁻⁶, arrotondamento); dicembre 2023 e 2025 = `farmtreat_sintesi.csv` | OK |
| 6 | ρ₂ (`TOTAL` std) da `diagnostica_rho.csv` | 0,9981 ≥ 0,71: Bai e Ng come confronto |
| 7 | `CP111`: gennaio 2023 del percorso ricalcolato = impatto dello script 18 | da verificare all'esecuzione |

Nota sulla soglia di Bai e Wang per `TOTAL`: 1,96 × 0,2321 = 0,4550, che la scaletta arrotonda a 0,46.

## Numeri principali

**`TOTAL`, impatto a gennaio 2023**

| Metodo | Ruolo | Effetto | RMSE h = 1 | Soglia | t | p empirico | Significativo (t / p) |
|---|---|---|---|---|---|---|---|
| FarmTreat, k = 14 | principale | 0,413 | 0,239 | 0,468 | 1,73 | 0,113 (7/62) | no / no |
| Benchmark OLS | robustezza | −0,218 | 0,263 | 0,515 | −0,83 | 0,452 (28/62) | no / no |
| Bai e Wang pre | robustezza | −0,409 | 0,232 | 0,455 | −1,76 | 0,113 (7/62) | no / no |
| Bai e Ng, ristima | confronto | −0,416 | — | — | — | — | — |
| Bai e Ng, tall-wide | confronto | −0,403 | — | — | — | — | — |

**`TOTAL`, cumulato di FarmTreat** (banda al 95% e p dei 181 blocchi)

| Esito | Effetto | Banda al 95% | p dei blocchi |
|---|---|---|---|
| Dicembre 2023 | 2,170 | [0,101; 3,843] | 0,027 (5/182) |
| Dicembre 2025 | 7,948 | [5,715; 9,376] | 0,005 (1/182, il minimo) |

Per la sezione 8 di `scelte_cv.md`, un p al minimo si scrive "più grande di qualunque periodo di 36 mesi del
pre", non "p = 0,005".

**`TOTAL`, effetto medio sui 36 mesi** (punti al mese; dai passi 3.1 e 3.3)

| Metodo | Effetto medio | IC al 95% | p |
|---|---|---|---|
| Bai e Wang pre | 0,113 | [−0,009; 0,236] | 0,070 |
| Bai e Ng, ristima | 0,113 | [0,021; 0,205] | 0,016 |
| Bai e Ng, tall-wide (confronto) | 0,115 | [0,020; 0,209] | 0,017 |

**`CP111`, impatto a gennaio 2023**

| Metodo | Ruolo | Effetto | RMSE h = 1 | Soglia | t | p empirico | Significativo (t / p) |
|---|---|---|---|---|---|---|---|
| FarmTreat, k = 14 | principale | 2,819 | 0,334 | 0,654 | 8,44 | 0,016 (1/61, il minimo) | sì / sì |
| Benchmark OLS | robustezza | 2,436 | 0,367 | 0,718 | 6,65 | 0,016 (1/61) | sì / sì |
| Bai e Wang pre | robustezza | 1,901 | 0,336 | 0,658 | 5,66 | 0,016 (1/61) | sì / sì |

Un p al minimo vuol dire che l'effetto è più grande di tutti i 60 errori della CV del metodo (il più grande è
1,56 con FarmTreat, 1,36 con OLS, 1,57 con Bai e Wang).

Il cumulato di `CP111` (appendice) è in `tre_numeri_cumulati.csv`, dopo l'esecuzione dello script.

La lettura dei risultati nel paper segue la scaletta, step 5.4, e le sezioni 4 e 5 di `scelte_cv.md`.
