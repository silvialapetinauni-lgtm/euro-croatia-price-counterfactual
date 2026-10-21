# `data/processed/` — dati trasformati (MEMORANDUM v2.11)

Prodotti da `R/fase1_dati/03_trasforma_dati.R` a partire da `data/raw/hicp_minr_I25.rds`
(data dell'ultima esecuzione in `supporto/data_esecuzione.txt`). Non si modificano a mano:
per cambiarli si cambia lo script e lo si rilancia (circa 20 secondi).

## Formato comune

- Ogni file esiste in `.rds` (per R) e `.csv` (per Python o Excel), con lo stesso contenuto.
- File "larghi": una riga per mese, gen 2005 – dic 2025 (252 mesi: 216 pre, 36 post);
  prima colonna `time`, poi una colonna per serie con id `PAESE_VOCE` (es. `DE_CP011`).
- Valori: variazioni mensili y_t = 100 × (log P_t − log P_{t−1}), in punti percentuali.
- Nessun valore mancante.

## Sottocartelle e step della pipeline

| Cartella | Cosa contiene | Step in cui si usa |
|---|---|---|
| [`croazia/`](croazia/) | le serie trattate HR_TOTAL e HR_CP111: grezze, destagionalizzate a due blocchi, medie stagionali | Fase 2 (grezze, ricalcolo per finestra), Fase 3 (destagionalizzate + medie per tornare ai livelli) |
| [`controlli_gruppi/`](controlli_gruppi/) | pannello dei controlli a livello di gruppi ECOICOP (1.113 serie, 25 paesi) | Fase 2 (grezze), Fase 3 (PCA/fattori: `std` o `nostd`) |
| [`controlli_divisioni/`](controlli_divisioni/) | pannello dei controlli a livello di divisioni ECOICOP (325 serie) | come i gruppi, come alternativa / robustezza |
| [`benchmark/`](benchmark/) | stessa voce negli altri 25 paesi (TOTAL, CP111); TOTAL anche non destagionalizzato | Fase 2 e 3: benchmark a bassa dimensione (OLS); Fase 4: placebo tra paesi (TOTAL grezzo) |
| [`supporto/`](supporto/) | calendario, deviazioni standard, elenchi delle serie | in tutte le fasi, per indici temporali, dummy e controlli |

## Scelte (v2.11)

- **Completezza**: una serie (coppia paese × voce) si tiene se ha tutti i livelli da dic 2004 a
  dic 2025, positivi; si scarta solo quella serie, non la voce negli altri paesi.
- **Croazia**: medie stagionali in due blocchi (2005–2012, 2013–2022, break dell'ingresso
  nell'UE), calcolate solo sul pre; il post (2023–2025) usa il blocco 2 e non entra in nessuna media.
  Per HR_CP111 gennaio 2017 (IVA sulla ristorazione) è escluso dalla media dei gennaio ma resta
  nella serie. Nessun gradino di livello per CP111.
- **Controlli e benchmark**: un solo set di 12 medie su tutto il campione 2005–2025, senza break.
- **Standardizzazione**: solo i controlli (media 0, sd 1 su 2005–2025). Croazia e benchmark
  restano in punti percentuali.
- **CV**: medie stagionali e standardizzazione vanno ricalcolate in ogni finestra partendo dai
  file `*_inflazione_grezza`; i file destagionalizzati qui usano tutto il campione.
