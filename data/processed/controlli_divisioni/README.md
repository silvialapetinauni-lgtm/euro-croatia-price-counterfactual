# `controlli_divisioni/` — pannello dei controlli, livello divisioni ECOICOP

325 serie: divisioni ECOICOP `CPxx` (es. `DE_CP01`) dei 25 paesi di controllo (UE27 senza HR e BG), solo serie complete.
Uso: alternativa con meno serie (k = 2 con Bai e Ng), per confronto e robustezza. Le stesse colonne, nello stesso ordine, in tutti e tre i file.

| File | Contenuto | Step |
|---|---|---|
| `controlli_divisioni_inflazione_grezza` | variazioni mensili non destagionalizzate | **Fase 2 (CV)**: destagionalizzazione e standardizzazione ricalcolate in ogni finestra |
| `controlli_divisioni_destag_nostd` | destagionalizzate con 12 medie su tutto il campione 2005–2025 (media 0, non scalate) | **Fase 3**: PCA senza standardizzazione (confronto) |
| `controlli_divisioni_destag_std` | come sopra, divise per la deviazione standard 2005–2025 (media 0, sd 1) | **Fase 3**: PCA per i fattori di Bai e Wang e FarmTreat |

Medie e deviazioni standard usate: `../supporto/deviazioni_standard_controlli`.
