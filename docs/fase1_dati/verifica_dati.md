# Verifica dei dati (Fase 1)

Risultato di `R/02_verifica_dati.R` sui dati in `data/raw/` (Eurostat `prc_hicp_minr`, unità I25,
e `prc_hicp_iw`, scaricati a ottobre 2026). Tabella completa: `output/fase1_dati/verifica_dati.csv`;
rumore delle serie croate: `output/fase1_dati/rumore_serie_croate.csv`.

**Esito: i dati sono adatti all'analisi descritta nel memorandum.** Tutti i 30 controlli sono superati
(27 originali + 3 sul rumore delle serie croate, aggiunti il 21/10/2026, step 1b.3).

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
- Placebo nel tempo (aggiornato il 9 novembre 2026): uno solo, **gennaio 2017**, 144 mesi pre e 36 di
  post finto (fino a dicembre 2019, prima del COVID e del trattamento vero), deciso il 7 novembre 2026
  (`docs/scelte_cv.md`, sezione 9). Nella prima versione di questo controllo c'erano i due placebo del
  memorandum fino alla v2.16: gennaio 2018 (156 mesi pre; con 36 mesi di post includeva il COVID) e
  gennaio 2021 (solo 24 mesi di post prima del 2023).

## Struttura fattoriale

PCA sui 1.113 gruppi di controllo, variazioni log mensili, medie per mese di calendario tolte,
standardizzate, gennaio 2005 – dicembre 2022 (215 × 1.113):

- Varianza spiegata da 1 / 3 / 5 / 10 fattori: 7,3% / 13,1% / 17,6% / 25,4%.
- Criterio IC_p2 di Bai e Ng (kmax = 15): **3 fattori**.

I fattori comuni esistono e Bai-Ng ne seleziona pochi, come previsto. Spiegano però una quota
modesta della varianza delle variazioni mensili, che sono molto rumorose: è un punto da discutere
nel paper e una ragione in più per FarmTreat (che usa anche la parte idiosincratica) e per la
robustezza con le variazioni annuali.

## Rumore delle serie croate (memorandum v2.12, Sez. 6)

Quanto i fattori dei controlli spiegano le serie croate **prima dell'euro**. È il primo passo di
Bai e Wang: se i fattori spiegano poco, il controfattuale è impreciso.

Come è calcolato (tutto sul solo pre, gennaio 2005 – dicembre 2022, 216 mesi):

- controlli: file `*_inflazione_grezza` di `data/processed/`, medie per mese di calendario tolte e
  (versione standardizzata) divisi per la deviazione standard, entrambe calcolate sul solo pre;
- PCA sui controlli; varianza spiegata = quota della varianza del pannello spiegata dai primi k fattori;
- R² pre = R² della regressione della serie croata destagionalizzata a due blocchi
  (`hr_destag_2blocchi`) su costante e primi k fattori; per CP111 anche l'impulso di gennaio 2017,
  come nella regressione pre di Bai e Wang.

Pannelli e k come nei metodi della v2.12: divisioni con k = 2 (Bai e Wang, Bai e Ng), gruppi con
k = 14 (PCR e FarmTreat, k della CV v2.8, da riconfermare nella Fase 2); gruppi con k = 3 solo per
confronto con la Tabella 14 del memorandum.

**Versione standardizzata (principale)**

| Pannello | N | k | Uso | Varianza spiegata da 1 / 3 / 5 fattori | Varianza spiegata da k fattori | R² pre TOTAL | R² pre CP111 |
|---|---|---|---|---|---|---|---|
| Divisioni | 325 | 2 | Bai e Wang, Bai e Ng | 9,7 / 18,3 / 23,4% | 14,8% | **0,53** | **0,56** |
| Gruppi | 1.113 | 14 | PCR, FarmTreat | 7,3 / 13,1 / 17,6% | 30,4% | **0,56** | **0,59** |
| Gruppi | 1.113 | 3 | confronto Tab. 14 | 7,3 / 13,1 / 17,6% | 13,1% | 0,43 | 0,54 |

**Versione non standardizzata (confronto)**

| Pannello | N | k | Varianza spiegata da 1 / 3 / 5 fattori | Varianza spiegata da k fattori | R² pre TOTAL | R² pre CP111 |
|---|---|---|---|---|---|---|
| Divisioni | 325 | 2 | 14,7 / 31,3 / 41,6% | 23,5% | **0,00** | 0,10 |
| Gruppi | 1.113 | 14 | 7,1 / 17,2 / 24,8% | 46,2% | 0,42 | 0,34 |
| Gruppi | 1.113 | 3 | 7,1 / 17,2 / 24,8% | 17,2% | 0,00 | 0,08 |

Come leggerlo:

- **Standardizzata: i fattori spiegano circa metà delle variazioni mensili di TOTAL e CP111**
  (R² 0,53–0,59). Le variazioni mensili delle singole voci dei controlli sono invece molto rumorose:
  i fattori spiegano solo il 13–30% della varianza del pannello. È il quadro della Sez. 6.2 del
  memorandum: i fattori sono stimati bene lo stesso, il limite è la precisione sulle serie croate.
- **Confronto con la Tabella 14 del memorandum** (gruppi, k = 3): la varianza spiegata è identica
  (7,3 / 13,1 / 17,6%). Gli R² sono un po' più alti (TOTAL 0,43 contro 0,40; CP111 0,54 contro 0,45)
  per le scelte della v2.11: due blocchi stagionali croati e, per CP111, l'impulso di gennaio 2017
  (senza impulso l'R² di CP111 è 0,44, come nel memorandum).
- **Non standardizzata: con pochi fattori l'R² di TOTAL crolla a circa zero** (0,003 con le
  divisioni e k = 2). Senza standardizzazione i primi fattori seguono le serie più volatili (che
  pesano di più nella varianza) e non il movimento comune che conta per l'indice generale croato;
  servono molti fattori (k = 14) per recuperare un R² di 0,42. È un argomento a favore della
  standardizzazione come versione principale (Sez. 5.6), da confermare con la CV (Fase 2).
- L'R² non è la misura decisiva: per l'effetto dell'euro conta l'errore del controfattuale sul
  livello dei prezzi, che si misura con la cross-validation (Sez. 6.2 e 10).

Nel paper (Sez. 6.3 del memorandum): varianza spiegata del pannello, R² pre di TOTAL e CP111 e,
dopo la Fase 2, la tabella dell'effetto minimo rilevabile.

## Da tenere presente nella pulizia

- Valori ≤ 0: nei gruppi solo in Bulgaria (esclusa); 2 valori in classi estoni, da escludere
  prima di prendere i logaritmi (già esclusi nei conteggi sopra).
- Alcuni salti mensili molto grandi (es. DE CP082 dicembre 2014, HU CP063 aprile 2008,
  SK CP091 dicembre 2005): probabilmente cambi di regolazione o di metodo, da controllare.
