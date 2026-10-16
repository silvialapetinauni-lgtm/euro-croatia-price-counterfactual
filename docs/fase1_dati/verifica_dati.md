# Verifica dei dati (Fase 1)

Risultato di `R/02_verifica_dati.R` sui dati in `data/raw/` (Eurostat `prc_hicp_minr`, unità I25,
e `prc_hicp_iw`, scaricati a ottobre 2026). Tabella completa: `output/fase1_dati/verifica_dati.csv`.

**Esito: i dati sono adatti all'analisi descritta nel memorandum.** Tutti i 27 controlli sono superati.

## Campioni

| | Memorandum | Dati |
|---|---|---|
| T0 (gen 2005 – dic 2022) | ≈ 216 | 216 |
| T1 (gen 2023 – dic 2025) | 36 | 36 |
| Inizio serie croate | da verificare | dicembre 1997 (gruppi, divisioni, totale) |

Le serie sono considerate complete se non hanno mesi mancanti né valori ≤ 0 tra gennaio 2005 e dicembre 2025.

## Dimensioni del problema

| Livello | N controlli (UE25) | con NO/IS/CH | n0 croate | N/T0 |
|---|---|---|---|---|
| Totale | 25 | 27 | 1 | 0,1 |
| Divisioni | 325 | 351 | 13 | 1,5 |
| **Gruppi (principale)** | **1.113** | 1.198 | **46** | **5,2** |
| Classi (robustezza) | 2.711 | 2.907 | 103 | 12,6 |
| Sottoclassi | 1.481 | 1.481 | 0 | — |

- Gruppi: corrisponde al disegno B della Tabella 1 (≈ 1.000 serie, N/T0 ≈ 5). Anche nella finestra
  iniziale della CV (120 mesi) N/n = 9,3: OLS sul pannello completo non esiste a nessuna origine.
- Classi: circa 108 per paese, non ≈ 90 come stimato nel memorandum (Tabella 1 da aggiornare).
- Sottoclassi: inutilizzabili, le serie croate partono a dicembre 2014.

## Unità trattate

- HICP totale croato (`TOTAL`, il CP00 del memorandum): completo.
- 46 gruppi croati su 50. Mancano CP013, CP022, CP103 (peso zero in Croazia) e CP082, che parte nel 2011.
  I 46 gruppi coprono il 100% della spesa croata nel 2023 e hanno pesi positivi nel 2023–2025.
- Voci per la sotto-domanda sull'eterogeneità, tutte complete: CP111 (ristoranti e bar),
  CP131 (cura della persona), CP011 (alimentari), CP045 (energia).

## Donor pool

- Tutti i 25 paesi UE (senza HR e BG) hanno gruppi completi: da 41 (DK, NL) a 48 (PL).
- Benchmark a bassa dimensione (disegno A): ogni voce croata ha tra 14 (CP102) e 25 controlli.
- Robustezza: Norvegia 37 gruppi, Svizzera 48, **Islanda 0** (il suo HICP parte nel 2015).
  Il donor pool esteso è quindi di fatto "+ Norvegia e Svizzera".

## Cross-validation e placebo

- CV rolling: 216 − 120 − 36 + 1 = 61 origini, come nel memorandum.
- Placebo gennaio 2018: 156 mesi pre. Con 36 mesi di post arriva a dicembre 2020 e include il COVID
  (il memorandum dice "prima del COVID"): usare 24 mesi di post (fino a dicembre 2019).
- Placebo gennaio 2021: con dati solo pre-2023 restano 24 mesi di post, non 36.

## Struttura fattoriale

PCA sui 1.113 gruppi di controllo, variazioni log mensili, medie per mese di calendario tolte,
standardizzate, gennaio 2005 – dicembre 2022 (215 × 1.113):

- Varianza spiegata da 1 / 3 / 5 / 10 fattori: 7,3% / 13,1% / 17,6% / 25,4%.
- Criterio IC_p2 di Bai e Ng (kmax = 15): **3 fattori**.

I fattori comuni esistono e Bai-Ng ne seleziona pochi, come previsto. Spiegano però una quota
modesta della varianza delle variazioni mensili, che sono molto rumorose: è un punto da discutere
nel paper e una ragione in più per FarmTreat (che usa anche la parte idiosincratica) e per la
robustezza con le variazioni annuali.

## Da tenere presente nella pulizia

- Valori ≤ 0: nei gruppi solo in Bulgaria (esclusa); 2 valori in classi estoni, da escludere
  prima di prendere i logaritmi (già esclusi nei conteggi sopra).
- Alcuni salti mensili molto grandi (es. DE CP082 dicembre 2014, HU CP063 aprile 2008,
  SK CP091 dicembre 2005): probabilmente cambi di regolazione o di metodo, da controllare.
