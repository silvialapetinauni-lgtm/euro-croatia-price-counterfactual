# Fase 3, step 3.6: gradino o rampa?

Script: `python/fase3_stime/20_persistenza.py`. Output: `output/fase3_stime/figure/persistenza_TOTAL.png`,
`output/fase3_stime/persistenza_sintesi.csv`. Riferimenti: memorandum v2.16, Sez. "Persistenza: gradino o
rampa?"; scaletta, step 3.6. Lo step 3.7 (confronti a coppie) è stato tolto il 7 novembre 2026: i
confronti tra i metodi si scrivono nelle conclusioni del paper.

## Cosa si fa

Si fanno un confronto visivo e una tabella, **solo con numeri già prodotti** dagli step 3.1–3.4 (script 14,
15, 17 e 18). Nessuna stima nuova e nessun test nuovo. `TOTAL`, versione std.

- **Figura, pannello A:** inflazione mensile croata osservata e controfattuali di FarmTreat, Bai e Ng
  (ristima), Bai e Wang (controfattuale pre) e benchmark OLS, gennaio 2023 – dicembre 2025, in punti al
  mese.
- **Figura, pannello B:** effetto cumulato sul livello dei prezzi. FarmTreat ha la banda al 95% dei 181
  blocchi. Bai e Ng (θ), Bai e Wang (τ*, effetto sistematico) e OLS compaiono solo come linee descrittive,
  senza bande, perché per il cumulato non si usano: il loro effetto minimo rilevabile è di 11–12 punti.
- **Come si legge:** gradino = salto a gennaio e poi cumulato piatto; rampa = cumulato che continua a
  salire.
- **Tabella:** i tre strumenti della lettura congiunta del memorandum, copiati dagli output esistenti.

Si è scelto di non mettere le medie per anno: non erano previste e la figura mostra lo stesso andamento.

## Controlli

- Il cumulato di FarmTreat ricalcolato come somma degli effetti mensili coincide con
  `farmtreat_mensile.csv` (differenza massima 3·10⁻⁶, dovuta all'arrotondamento).
- I mesi del post sono gli stessi per i quattro metodi, e l'inflazione osservata è la stessa in FarmTreat e
  in Bai e Ng.

## Numeri (`persistenza_sintesi.csv`)

| Strumento | Quantità | Unità | Stima | Intervallo / banda al 95% | p |
|---|---|---|---|---|---|
| FarmTreat | impatto a gennaio 2023 | punti sul livello | 0,413 | — | 0,113 (CV) |
| FarmTreat | cumulato a dicembre 2023 | punti sul livello | 2,170 | [0,101; 3,843] | 0,027 (blocchi) |
| FarmTreat | cumulato a dicembre 2025 | punti sul livello | 7,948 | [5,715; 9,376] | 0,005 (blocchi, minimo) |
| FarmTreat | effetto medio (cumulato / 36) | punti al mese | 0,221 | [0,159; 0,260] | 0,005 (blocchi) |
| Bai e Wang | a(1) − a(0) | punti al mese | 0,157 | [0,044; 0,269] | 0,006 |
| Bai e Wang | effetto medio sui 36 mesi | punti al mese | 0,113 | [−0,009; 0,236] | 0,070 |
| Bai e Ng (ristima) | effetto medio sui 36 mesi | punti al mese | 0,113 | [0,021; 0,205] | 0,016 |

Nella figura, il cumulato descrittivo a dicembre 2025 vale 4,1 per Bai e Ng, 4,1 per Bai e Wang (τ*) e 4,2
per OLS.

La lettura nel paper segue la tabella della lettura congiunta del memorandum, con l'avvertenza sul gradino
stagionale: una rampa misurata qui è un'accelerazione rispetto alla media croata 2013–2022, non rispetto a
zero.

**Dopo la Fase 4 (7 novembre 2026).** I placebo non permettono di attribuire all'euro l'andamento a rampa:
scarti cumulati simili compaiono in paesi senza cambio di moneta (`docs/fase4_robustezza/placebo_spazio.md`) e
l'effetto medio di Bai e Wang compare anche nel placebo del 2017 (`docs/fase4_robustezza/placebo_tempo.md`). Lettura
congiunta nel memorandum v2.17, sezione "Placebo e robustezza".
