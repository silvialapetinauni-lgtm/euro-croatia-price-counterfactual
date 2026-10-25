# Tabella finale della CV (`09_tabella_cv.R`, Fase 2, step 2.4) — 25 ottobre 2026, k aggiornato con lo step 2.5

Script: [`R/fase2_cv/09_tabella_cv.R`](../../R/fase2_cv/09_tabella_cv.R). Input: `output/fase2_cv/errori_cv.csv`
(script 08, già con Bai e Ng) e `output/fase2_cv/scelta_k.csv` (script 10, k di PCR e FarmTreat). Output in
`output/fase2_cv/tabelle/`:

| File | Contenuto |
|---|---|
| `tabella_cv.csv` | le celle come nella tabella, una riga per campione × serie × metodo |
| `tabella_cv_numeri.csv` | i numeri a precisione piena: `k`, `n_origini`, `rmse`, `rmse_rel`, `errore_medio` |
| `tabella_cv_TOTAL.tex`, `tabella_cv_CP111.tex` | tabelle LaTeX, tutte le origini |
| `tabella_cv_TOTAL_fino_giu2018.tex`, `tabella_cv_CP111_fino_giu2018.tex` | tabelle LaTeX, origini fino a giugno 2018 |

I `.tex` usano `booktabs` e `float` (`[H]`), come il memorandum: si incollano su Overleaf con
`\input{...}` o copiandoli. Compilati con il preambolo del memorandum: nessun errore e nessuna riga
troppo larga.

| # | Controllo | Esito |
|---|---|---|
| 1 | Tutte le origini: RMSE e RMSE relativo uguali a `rmse_cv.csv` (script 08) | **OK** |
| 2 | Origini usate: `TOTAL` 61 (43 fino a giugno 2018); `CP111` 60 / 49 / 36 (42 / 31 / 18) | **OK** |
| 3 | Benchmark uguale nelle due versioni | **OK** |

**Formato** (Tabella 24 del memorandum v2.14, `tab:cvschema`): RMSE sul livello dei prezzi per il
benchmark (punti percentuali), RMSE relativo al benchmark per gli altri metodi (sotto 1 il metodo lo
batte). Tra parentesi l'errore medio sul livello, osservato meno previsto: positivo vuol dire che il
metodo sottostima i prezzi. Bai e Wang pre e Bai e Ng alle divisioni con k = 2; PCR e FarmTreat ai gruppi
con il k scelto dalla CV (step 2.5, script 10): **k = 14 nella versione std, k = 21 nella nostd**. PCR e FarmTreat sono su due righe: lo schema
del memorandum le mette insieme, ma qui si vede che coincidono quasi sempre alla seconda cifra.
`CP111` senza le finestre che contengono gennaio 2017.

## `TOTAL`, tutte le origini (61)

| Metodo | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| Benchmark OLS (RMSE) | 0,26 (+0,06) | 0,92 (+0,70) | 3,93 (+3,43) | (uguale) | | |
| Bai e Wang pre | 0,88 (+0,08) | 1,16 (+0,87) | 1,04 (+3,81) | 0,99 (+0,07) | 1,21 (+0,53) | 1,49 (+4,55) |
| PCR, k della CV | 0,91 (+0,00) | **0,45** (−0,05) | **0,23** (+0,23) | 0,93 (+0,06) | 0,89 (+0,62) | 1,02 (+3,41) |
| FarmTreat, k della CV | 0,91 (+0,00) | **0,45** (−0,05) | **0,23** (+0,24) | 0,93 (+0,06) | 0,89 (+0,62) | 1,02 (+3,41) |
| Bai e Ng tall-wide | 0,88 (+0,08) | 1,15 (+0,84) | 1,11 (+3,98) | 1,03 (+0,06) | 1,21 (+0,51) | 1,48 (+4,47) |
| Bai e Ng con ristima | 0,88 (+0,08) | 1,16 (+0,87) | 1,08 (+3,93) | 1,00 (+0,07) | 1,21 (+0,53) | 1,49 (+4,53) |

## `CP111`, tutte le origini (60 / 49 / 36)

| Metodo | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| Benchmark OLS (RMSE) | 0,37 (+0,01) | 1,19 (−0,20) | 2,15 (+0,18) | (uguale) | | |
| Bai e Wang pre | 0,92 (+0,08) | 0,97 (+0,51) | 1,82 (+3,23) | 0,91 (+0,07) | 0,98 (+0,39) | 2,95 (+4,50) |
| PCR, k della CV | 0,91 (+0,08) | 1,04 (+0,55) | 1,26 (+1,62) | 0,92 (+0,09) | 0,98 (+0,63) | 2,06 (+3,72) |
| FarmTreat, k della CV | 0,91 (+0,08) | 1,03 (+0,51) | 1,25 (+1,58) | 0,92 (+0,09) | 0,98 (+0,64) | 2,06 (+3,72) |
| Bai e Ng tall-wide | 0,92 (+0,08) | 0,96 (+0,53) | 2,72 (+4,31) | 0,91 (+0,07) | 0,98 (+0,38) | 2,95 (+4,48) |
| Bai e Ng con ristima | 0,92 (+0,08) | 0,98 (+0,52) | 2,49 (+4,07) | 0,91 (+0,07) | 0,98 (+0,38) | 2,95 (+4,49) |

## Solo le origini fino a giugno 2018

Prima che il blocco tall di Bai e Ng contenga l'inflazione 2021–2022 (report dello script 07, sezione
Bai e Ng).

`TOTAL` (43 origini):

| Metodo | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| Benchmark OLS (RMSE) | 0,28 (+0,09) | 1,07 (+0,91) | 3,00 (+2,84) | (uguale) | | |
| Bai e Wang pre | 0,85 (+0,10) | 1,15 (+1,09) | **1,20** (+3,46) | 0,92 (+0,08) | 1,15 (+0,86) | 1,08 (+2,97) |
| PCR, k della CV | 0,85 (+0,02) | 0,32 (+0,04) | 0,26 (+0,15) | 0,84 (+0,06) | 0,78 (+0,58) | 0,86 (+2,45) |
| FarmTreat, k della CV | 0,85 (+0,02) | 0,31 (+0,05) | 0,25 (+0,17) | 0,84 (+0,06) | 0,78 (+0,58) | 0,86 (+2,45) |
| Bai e Ng tall-wide | 0,84 (+0,10) | 1,14 (+1,09) | **1,20** (+3,46) | 0,96 (+0,07) | 1,16 (+0,82) | 1,05 (+2,87) |
| Bai e Ng con ristima | 0,84 (+0,11) | 1,15 (+1,10) | **1,21** (+3,49) | 0,93 (+0,08) | 1,15 (+0,85) | 1,07 (+2,95) |

`CP111` (42 / 31 / 18 origini):

| Metodo | std, h = 1 | std, h = 12 | std, h = 36 | nostd, h = 1 | nostd, h = 12 | nostd, h = 36 |
|---|---|---|---|---|---|---|
| Benchmark OLS (RMSE) | 0,37 (+0,02) | 1,07 (+0,26) | 1,86 (+0,30) | (uguale) | | |
| Bai e Wang pre | 0,96 (+0,07) | 1,17 (+0,78) | **1,70** (+2,69) | 0,96 (+0,06) | 1,18 (+0,62) | 1,61 (+2,41) |
| PCR, k della CV | 0,96 (+0,10) | 1,25 (+1,03) | 1,82 (+2,96) | 0,90 (+0,07) | 1,22 (+0,73) | 1,92 (+3,15) |
| FarmTreat, k della CV | 0,97 (+0,10) | 1,23 (+0,97) | 1,80 (+2,89) | 0,90 (+0,07) | 1,22 (+0,74) | 1,92 (+3,15) |
| Bai e Ng tall-wide | 0,96 (+0,07) | 1,16 (+0,80) | **1,71** (+2,68) | 0,96 (+0,06) | 1,18 (+0,61) | 1,60 (+2,38) |
| Bai e Ng con ristima | 0,96 (+0,08) | 1,17 (+0,80) | **1,72** (+2,74) | 0,96 (+0,06) | 1,18 (+0,61) | 1,61 (+2,39) |

## Cosa dicono le tabelle

Cautela del memorandum (Sez. 10): le 61 origini non sono 61 informazioni indipendenti (a h = 36 coprono
meno di tre periodi che non si toccano). Differenze piccole, come un RMSE relativo di 0,97, non vanno
lette come vittorie.

1. **L'alta dimensione batte il benchmark?** Per `TOTAL`, versione std, sì, ed è netto con i gruppi:
   PCR e FarmTreat con k = 14 sbagliano meno della metà del benchmark a 12 mesi (0,45) e meno di un
   quarto a 36 (0,23), e sono quasi senza distorsione (errore medio +0,23 punti a 36 mesi contro +3,43).
   Con 2 fattori alle divisioni (Bai e Wang, Bai e Ng) no: tutti i metodi battono il benchmark di poco a
   1 mese (0,88–0,91), ma Bai e Wang e Bai e Ng lo perdono a 12 e 36 mesi (1,04–1,16). Per `CP111` a
   36 mesi nessun metodo batte il benchmark (PCR 1,26; Bai e Wang 1,82); a 12 mesi Bai e Wang e Bai e Ng
   sono a 0,96–0,97, cioè alla pari. Il benchmark di `CP111` è l'unico metodo quasi senza distorsione
   (+0,18); gli altri sottostimano i prezzi di ristoranti e bar di 1,6–4,3 punti a 36 mesi.
2. **Bai e Ng è vicino a Bai e Wang?** Sì, nelle origini fino a giugno 2018 coincidono (a 36 mesi, std:
   `TOTAL` 1,20 e 1,20; `CP111` 1,70 e 1,71). Su tutte le origini Bai e Ng si stacca a 36 mesi nella
   versione std (`TOTAL` 1,11 contro 1,04; `CP111` 2,72 contro 1,82), per il secondo fattore del 2021–2022
   che non esiste nel blocco wide. A 1 e 12 mesi e nella versione nostd sono sempre alla pari.
3. **La ristima migliora?** Solo dove c'è qualcosa da correggere: su tutte le origini, std, a 36 mesi
   (`TOTAL` da 1,11 a 1,08; `CP111` da 2,72 a 2,49), recuperando circa un quarto della distanza da Bai e
   Wang. Nelle origini fino a giugno 2018 e nella versione nostd non cambia nulla (differenze ≤ 0,03).
4. **Cosa cambia senza standardizzazione?** Per `TOTAL` si perde quasi tutto il vantaggio dei gruppi:
   la PCR, ognuna con il suo k (14 in std, 21 in nostd), passa da 0,45 a 0,89 a 12 mesi e da 0,23 a 1,02
   a 36, con una distorsione di +3,41 punti.
   Anche Bai e Wang e Bai e Ng peggiorano a 36 mesi (1,48–1,49 contro 1,04–1,11). Per `CP111` a 36 mesi
   tutti i metodi sono molto peggio del benchmark (2,1–3,0). A 1 e 12 mesi le due versioni sono simili.
   È coerente con le diagnostiche della Fase 1: senza standardizzare, con pochi fattori l'R² pre di `TOTAL`
   è circa 0 (`docs/fase1_dati/verifica_dati.md`). Con il proprio k (21, dopo aver allargato la griglia a
   40) la versione nostd migliora un po' rispetto a k = 14 (`TOTAL` a 12 mesi 0,89 contro 0,94), ma resta
   lontana dalla std. Dettagli della scelta in `docs/fase2_cv/controlli_10_scelta_k.md`.
