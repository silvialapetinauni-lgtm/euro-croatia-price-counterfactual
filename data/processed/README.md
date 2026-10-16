# Dati trasformati (MEMORANDUM v2.11)

Prodotti da `R/fase1_dati/03_trasforma_dati.R` il 16/10/2026 a partire da `data/raw/hicp_minr_I25.rds`. Ogni file e' salvato in `.rds` e `.csv`.
Formato largo: una riga per mese (gen 2005 - dic 2025, 252 mesi), colonna `time` e una colonna per serie (`PAESE_VOCE`).
Variazioni mensili: y_t = 100 * (log P_t - log P_{t-1}), in punti percentuali.

| File | Contenuto |
|---|---|
| `hr_inflazione_grezza` | HR_TOTAL e HR_CP111, variazioni mensili non destagionalizzate |
| `hr_destag_2blocchi` | HR_TOTAL e HR_CP111 meno le medie stagionali a due blocchi (non standardizzate) |
| `hr_medie_stagionali_2blocchi` | formato lungo (serie, blocco, mese, media): le 24 medie per serie, per tornare ai livelli |
| `controlli_gruppi_destag_nostd` | 1113 gruppi ECOICOP (`CPxxx`) dei 25 paesi, destagionalizzati su tutto il campione (media 0) |
| `controlli_gruppi_destag_std` | come sopra, divisi per la deviazione standard 2005-2025 (media 0, sd 1) |
| `controlli_divisioni_destag_nostd` | 325 divisioni ECOICOP (`CPxx`) dei 25 paesi, destagionalizzate su tutto il campione |
| `controlli_divisioni_destag_std` | come sopra, standardizzate (media 0, sd 1) |
| `controlli_gruppi_inflazione_grezza` | gruppi, variazioni mensili non destagionalizzate (per ricalcolare tutto nella CV) |
| `controlli_divisioni_inflazione_grezza` | divisioni, variazioni mensili non destagionalizzate |
| `benchmark_TOTAL_destag` | TOTAL dei 25 paesi, destagionalizzato su tutto il campione, non standardizzato |
| `benchmark_CP111_destag` | CP111 dei 25 paesi, destagionalizzato su tutto il campione, non standardizzato |
| `calendario` | time, anno, mese, post (TRUE da gen 2023), blocco_hr (1 = 2005-2012, 2 = dal 2013), impulso_CP111_2017 |
| `deviazioni_standard_controlli` | formato lungo (pannello, serie, media, sd) delle serie destagionalizzate usate per `std` |
| `elenco_serie` | serie incluse in ogni pannello (gruppi, divisioni, benchmark_TOTAL, benchmark_CP111) |
| `elenco_serie_scartate` | serie scartate per incompletezza, con il motivo |

## Scelte

Completezza: una serie (coppia paese x voce) e' tenuta se ha tutti i livelli da dicembre 2004 a dicembre 2025, positivi; si scarta solo quella serie, non la voce negli altri paesi. Croazia (HR_TOTAL, HR_CP111): 12 medie per mese di calendario in due blocchi, 2005-2012 e 2013-2022 (break dell'ingresso nell'UE), calcolate solo sul pre (fino a dicembre 2022); i mesi del post non entrano in nessuna media e usano le medie del blocco 2. Per HR_CP111 gennaio 2017 (aumento dell'IVA sulla ristorazione) e' escluso dalla media dei gennaio del blocco 2, ma resta nella serie ed e' destagionalizzato; nessun gradino di livello per CP111 (lo sostituiscono le medie a blocchi). Controlli e benchmark: un solo set di 12 medie su tutto il campione 2005-2025, senza break (non sono trattati). Standardizzazione solo dei controlli (media 0, sd 1 su 2005-2025); serie croate e benchmark restano in punti percentuali. Nella CV la standardizzazione e la destagionalizzazione vanno ricalcolate in ogni finestra a partire dai file `*_inflazione_grezza`.

`dati_preparati.rds`, se presente, e' la versione precedente (v2.8) e non e' prodotto da questo script.
