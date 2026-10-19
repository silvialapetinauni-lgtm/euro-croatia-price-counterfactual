# `supporto/` — tabelle di servizio

| File | Contenuto | Step |
|---|---|---|
| `calendario` | una riga per mese: `time`, `anno`, `mese`, `post` (TRUE da gen 2023), `blocco_hr` (1 = 2005–2012, 2 = dal 2013), `impulso_CP111_2017` (1 solo a gen 2017) | **tutte le fasi**: dividere pre/post, finestre della CV, blocchi stagionali croati |
| `deviazioni_standard_controlli` | formato lungo (`pannello`, `serie`, `media`, `sd`) delle serie destagionalizzate usate per la versione `std` | **Fase 3**: riportare i fattori alla scala originale; la CV invece le ricalcola per finestra |
| `elenco_serie` | per ogni pannello (gruppi, divisioni, benchmark_TOTAL, benchmark_CP111) le serie incluse | **tutte le fasi**: sapere quali serie entrano; tabelle del paper |
| `elenco_serie_scartate` | serie scartate per incompletezza, con il motivo (es. "48 mesi mancanti su 253") | documentazione del donor pool (paper) |
| `data_esecuzione.txt` | data dell'ultima esecuzione di `03_trasforma_dati.R` | — |
