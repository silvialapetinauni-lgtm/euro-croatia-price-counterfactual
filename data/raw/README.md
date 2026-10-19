# `data/raw/` — dati originali

Dati scaricati da Eurostat con `R/fase1_dati/01_download_hicp.R`. **Non si modificano a mano**:
ogni trasformazione passa da uno script. Per riscaricare, cancellare il file e rilanciare lo script
(Eurostat rivede le serie: annotare la data del download).

| File | Contenuto | Formato | Usato in |
|---|---|---|---|
| `hicp_minr_I25.rds` | indici HICP mensili, ECOICOP v2 (Eurostat `prc_hicp_minr`), base 2025 = 100 (`I25`); gen 1996 – dic 2025; UE27 + NO, IS, CH; 553 codici (TOTAL, divisioni `CPxx`, gruppi `CPxxx`, classi, sottoclassi, aggregati speciali) | lungo: `unit`, `coicop18`, `geo`, `time` (`"AAAA-MM"`), `values` | **input di tutto**: verifica (02), trasformazioni (03), verifiche sulle scelte (04, 05, python) |
| `hicp_iw.rds` | pesi delle voci, per mille, annuali 2005–2025 (Eurostat `prc_hicp_iw`) | lungo: `coicop18`, `statinfo`, `geo`, `time` (`"AAAA"`), `values` | verifica (02); in Fase 3 per aggregare gli effetti delle voci croate |
| `conteggi.csv` | numero di serie complete per livello ECOICOP: N controlli (25 paesi), con NO/IS/CH, voci croate n0, T0 = 216, rapporto N/T0 | una riga per livello | Fase 1, scelta del livello dei controlli (gruppi: N = 1.113; divisioni: N = 325) |

Download: ottobre 2026. Attenzione: la Grecia è `EL`, non `GR`; non mescolare con il vecchio
`prc_hicp_midx` (ECOICOP v1, base 2015).
