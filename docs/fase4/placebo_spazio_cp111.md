# Fase 4, step 4.2b: placebo nello spazio sull'impatto di `CP111` (usato come controllo)

Script: `R/fase4_robustezza/23_placebo_spazio_cp111.R`. Regola: `docs/scelte_cv.md`, sezione 11, scritta e
committata prima di stimarlo.

**Stato: usato nel paper dal 9 novembre 2026** (decisione del gruppo), nella sezione dei placebo come "Step 2b"
(`paper/sezioni/fase4_placebo/fase4_placebo_cp111.tex`), **come controllo del risultato su `CP111`, non come
test**. Nel paper si dichiara che la decisione di farlo è arrivata dopo aver visto i risultati di `TOTAL` e
quella di usarlo dopo aver visto il suo risultato. Non cambia il test sull'impatto di `CP111` (sezione 4 di
`scelte_cv.md`).

## Cosa si fa

Il disegno è quello del placebo su `TOTAL` (sezione 10), ma sulla serie dei ristoranti e bar:
- **paesi finti trattati:** gli stessi 14 paesi UE da prima del 2004;
- **controlli:** gli stessi, cioè il pannello della stima vera senza le serie del paese, con la Croazia mai tra
  i controlli;
- **metodo:** FarmTreat, k = 14, versione std;
- **serie trattata:** `CP111` del paese, destagionalizzata con un set di medie del pre e senza impulso;
- **statistica letta:** |impatto di gennaio 2023| / RMSE pre, come t con l'errore in campione;
- **lettura:** posizione della Croazia tra i 15 casi.

## Controlli

- Impatto croato rifatto uguale alla Fase 3 (differenza 3·10⁻⁷).
- Serie del paese tolte dai controlli.
- Destagionalizzazione corretta.

## Risultato

| Posizione | Unità | Impatto gen 2023 | RMSE pre | \|impatto\| / RMSE pre |
|---|---|---|---|---|
| **1** | **HR (Croazia)** | **2,82** | 0,264 | **10,70** |
| 2 | LU | 2,12 | 0,251 | 8,44 |
| 3 | ES | 0,31 | 0,082 | 3,82 |
| 4 | SE | 0,88 | 0,235 | 3,76 |
| 5 | BE | 0,38 | 0,133 | 2,88 |
| 6–15 | EL, PT, DK, IE, NL, DE, AT, FR, IT, FI | da −0,58 a 0,88 | | da 2,48 a 0,03 |

**La Croazia è 1ª su 15**, quindi p = 1/15 ≈ 0,067, il minimo possibile con 15 casi. L'unico paese vicino è il
Lussemburgo (2,12 punti). Tabella completa in `output/fase4_robustezza/placebo_spazio_cp111_sintesi.csv`.
