# Lasso di FarmTreat ed effetto minimo rilevabile (`11_lasso_mde.R`, Fase 2, step 2.6) — 25 ottobre 2026

Script: [`R/fase2_cv/11_lasso_mde.R`](../../R/fase2_cv/11_lasso_mde.R). Usa i k scelti nello step 2.5
(script 10): **k = 14 nella versione std, k = 21 nella nostd**, per PCR e FarmTreat. Input: file degli
script 07, 08 e 10 in `output/fase2_cv/`. Ordine di esecuzione: 07 → 08 → 10 → 09 → 11.

Output in `output/fase2_cv/tabelle/`:

| File | Contenuto |
|---|---|
| `lasso_sintesi.csv` | per serie × versione: origini con almeno una serie selezionata, serie per origine, differenza FarmTreat − PCR (al mese e sul livello a 12 e 36 mesi, media e massimo del valore assoluto) |
| `lasso_serie.csv` | serie selezionate dal lasso, con nome leggibile e numero di origini (su 61) |
| `mde.csv` | effetto minimo rilevabile per versione × serie × metodo × campione (`tutte`, `fino_giu2018`) × h, con `rmse`, `mde` e `mde_al_mese` (= `mde` / h) |
| `mde_std.tex`, `mde_nostd.tex` | tabelle LaTeX nel formato della Tabella 27 del memorandum v2.14 (std nel testo, nostd in appendice) |
| `lasso_serie_std.tex` | serie selezionate, versione std |

I `.tex` sono compilati con il preambolo del memorandum: nessun errore e nessuna riga troppo larga
(`lasso_serie_std.tex` usa anche il pacchetto `array`, già caricato da `tabularx`).

| # | Controllo | Esito |
|---|---|---|
| 1 | Le frequenze delle serie tornano con `n_selezionate` di ogni origine | **OK** |
| 2 | 72 righe dell'effetto minimo rilevabile su tutte le origini; nel sottocampione 43 origini per `TOTAL`, 42 / 31 / 18 per `CP111` | **OK** |
| 3 | Dove il lasso non seleziona nulla, FarmTreat coincide con la PCR | **OK** (differenza < 10⁻¹⁰) |

**Nomi delle serie.** Paese + gruppo ECOICOP v2 (COICOP 2018, base 2025 = 100, dataset `prc_hicp_minr`):
nome ufficiale inglese, con l'italiano tra parentesi (verificati il 28 ottobre 2026).

## 1. Lasso di FarmTreat

| Serie | Versione | k | Origini con almeno una serie (su 61) | Serie per origine | FarmTreat − PCR, media al mese | Sul livello, h = 12 (media / max) | Sul livello, h = 36 (media / max) |
|---|---|---|---|---|---|---|---|
| `TOTAL` | std | 14 | **20 (33%)** | 1–3 | **0,008** | 0,01 / 0,20 | 0,04 / 0,35 |
| `TOTAL` | nostd | 21 | 0 | — | 0 | 0 / 0 | 0 / 0 |
| `CP111` | std | 14 | **20 (33%)** | **1–7** | 0,008 | 0,03 / 0,23 | 0,05 / 0,23 |
| `CP111` | nostd | 21 | 9 (15%) | 2 | 0,002 | 0,01 / 0,12 | 0,03 / 0,26 |

Punti percentuali, valore assoluto; medie su tutte le 61 origini (anche quelle in cui il lasso non
seleziona nulla, dove la differenza è 0). Nelle sole origini con selezione, la differenza media al mese è
0,024 per `TOTAL` e 0,025 per `CP111` (std).

Serie selezionate, versione std:

| Serie croata | Serie selezionata | Origini (su 61) |
|---|---|---|
| `TOTAL` | `ES_CP073` Spagna, Passenger transport services (servizi di trasporto passeggeri) | 19 |
| | `DE_CP074` Germania, Transport services of goods (servizi di trasporto merci) | 3 |
| | `CY_CP072` Cipro, Operation of personal transport equipment (esercizio dei mezzi di trasporto personali) | 2 |
| `CP111` | `EL_CP097` Grecia, Newspapers, books and stationery (giornali, libri e cancelleria) | 17 |
| | `BE_CP055` Belgio, Tools and equipment for house and garden (utensili e attrezzature per casa e giardino) | 14 |
| | `EL_CP074` Grecia, Transport services of goods (servizi di trasporto merci) | 14 |
| | `HU_CP096` Ungheria, Cultural services (servizi culturali) | 12 |
| | `SK_CP071` Slovacchia, Purchase of vehicles (acquisto di mezzi di trasporto) | 10 |
| | `LT_CP101` Lituania, Early childhood and primary education (istruzione prescolare e primaria) | 7 |
| | `HU_CP023` Ungheria, Tobacco (tabacco) | 6 |
| | `EL_CP133` Grecia, Social protection (protezione sociale) | 4 |

Versione nostd, `CP111`: `LV_CP074` Lettonia, Transport services of goods (servizi di trasporto merci) e
`LV_CP139` Lettonia, Other services (altri servizi), insieme, in 9 origini.

**Lettura.** Come atteso dal report dello script 07: per `TOTAL` (std) il lasso seleziona quasi sempre
`ES_CP073`, in 20 origini su 61, e sposta la previsione di meno di 0,01 punti al mese. Per `CP111` seleziona
1–7 serie nel 33% delle origini. Le serie scelte per `CP111` non hanno un legame economico evidente con
ristoranti e bar, e cambiano da un'origine all'altra: il lasso coglie correlazioni di campione, non un
meccanismo. **Il controfattuale di FarmTreat è di fatto quello della PCR**, in tutte e due le serie e le
versioni (al massimo 0,35 punti sul livello a 36 mesi, in una sola origine).

## 2. Effetto minimo rilevabile

**Effetto minimo rilevabile = 2,8 × RMSE della CV** (potenza 80%, test bilaterale al 5%: 1,96 + 0,84),
in punti percentuali sul livello dei prezzi. h = 1 è l'impatto (gennaio 2023), h = 12 il cumulato a
dicembre 2023, h = 36 a dicembre 2025. Calcolato solo dagli errori della CV, cioè su dati pre-euro:
nessun dato croato dopo il 2022 entra in questa tabella, che resta fissata prima delle stime.

Bai e Ng in due modi, affiancati, senza scegliere: **(a)** RMSE su tutte le 61 origini; **(b)** RMSE sulle
sole origini fino a giugno 2018, dove i fattori del blocco tall e di quello wide coincidono (report dello
script 07, sezione Bai e Ng).

### Versione std (testo)

| Serie | Specificazione | Impatto (h = 1) | Dic. 2023 (h = 12) | Dic. 2025 (h = 36) |
|---|---|---|---|---|
| `TOTAL` | benchmark OLS | 0,7 | 2,6 | 11,0 |
| | **FarmTreat, gruppi, k = 14** | **0,7** | **1,2** | **2,5** |
| | PCR, gruppi, k = 14 | 0,7 | 1,2 | 2,5 |
| | Bai e Wang pre, divisioni, k = 2 | 0,6 | 3,0 | 11,4 |
| | Bai e Ng tall-wide (a) | 0,7 | 3,0 | 12,2 |
| | Bai e Ng tall-wide (b) | 0,7 | 3,4 | 10,0 |
| | Bai e Ng con ristima (a) | 0,6 | 3,0 | 11,9 |
| | Bai e Ng con ristima (b) | 0,7 | 3,4 | 10,1 |
| `CP111` | benchmark OLS | 1,0 | 3,3 | **6,0** |
| | FarmTreat, gruppi, k = 14 | 0,9 | 3,4 | 7,5 |
| | PCR, gruppi, k = 14 | 0,9 | 3,5 | 7,6 |
| | Bai e Wang pre, divisioni, k = 2 | 0,9 | 3,2 | 10,9 |
| | Bai e Ng tall-wide (a) | 0,9 | 3,2 | 16,3 |
| | Bai e Ng tall-wide (b) | 1,0 | 3,5 | 8,9 |
| | Bai e Ng con ristima (a) | 0,9 | 3,3 | 15,0 |
| | Bai e Ng con ristima (b) | 1,0 | 3,5 | 9,0 |
| Riferimento | Eurostat, `TOTAL` | 0,04–0,18 | BCE: ≲ 0,4 sull'inflazione annua | |

- Per `TOTAL` i numeri di FarmTreat/PCR (0,7 / 1,2 / 2,5) e di Bai e Wang (0,6 / 3,0 / 11,4) sono quelli
  della Tabella 27 del memorandum v2.14. Per `CP111` cambiano, perché la Tabella 27 usava ancora la
  stagionalità della v2.8: FarmTreat/PCR 0,9 / 3,4–3,5 / 7,5–7,6 (prima 0,9 / 2,9 / 5,7), Bai e Wang
  0,9 / 3,2 / 10,9 (prima 0,9 / 3,1 / 6,4). **La Tabella 27 va aggiornata** per `CP111` e per Bai e Ng,
  che lì usava provvisoriamente l'RMSE della PCR.
- **Bai e Ng (a) e (b).** (b) è più basso a 36 mesi (`TOTAL` 10,0 contro 12,2; `CP111` 8,9 contro 16,3)
  ma più alto a 12 mesi (`TOTAL` 3,4 contro 3,0). Il sottocampione non cambia solo il problema dei fattori:
  cambia anche il periodo (anche il benchmark di `TOTAL` passa da 2,6 a 3,0 a 12 mesi). Il confronto
  pulito è con Bai e Wang sullo stesso sottocampione, e lì coincidono: `TOTAL` 3,4 e 10,1 per Bai e Wang,
  3,4 e 10,0 per Bai e Ng (`mde.csv`).
- Per `CP111` a 36 mesi l'effetto minimo rilevabile più basso è quello del benchmark (6,0).

### Versione nostd (appendice)

| Serie | Specificazione | Impatto (h = 1) | Dic. 2023 (h = 12) | Dic. 2025 (h = 36) |
|---|---|---|---|---|
| `TOTAL` | benchmark OLS | 0,7 | 2,6 | 11,0 |
| | FarmTreat / PCR, gruppi, k = 21 | 0,7 | 2,3 | 11,2 |
| | Bai e Wang pre, divisioni, k = 2 | 0,7 | 3,1 | 16,4 |
| | Bai e Ng tall-wide (a) / (b) | 0,8 / 0,8 | 3,1 / 3,5 | 16,3 / 8,8 |
| | Bai e Ng con ristima (a) / (b) | 0,7 / 0,7 | 3,1 / 3,4 | 16,4 / 9,0 |
| `CP111` | benchmark OLS | 1,0 | 3,3 | 6,0 |
| | FarmTreat / PCR, gruppi, k = 21 | 0,9 | 3,3 | 12,4 |
| | Bai e Wang pre, divisioni, k = 2 | 0,9 | 3,3 | 17,8 |
| | Bai e Ng tall-wide (a) / (b) | 0,9 / 1,0 | 3,3 / 3,5 | 17,7 / 8,3 |
| | Bai e Ng con ristima (a) / (b) | 0,9 / 1,0 | 3,3 / 3,5 | 17,8 / 8,4 |

All'impatto le due versioni sono uguali; a 12 e 36 mesi la versione nostd vede molto meno (per `TOTAL`
FarmTreat 2,3 e 11,2 contro 1,2 e 2,5).

## 3. Cosa potremo dire sull'effetto dell'euro

Specificazione principale per `TOTAL`: FarmTreat, gruppi, k = 14, versione std (test principale
all'impatto, memorandum v2.12). "Effetto minimo rilevabile" vuol dire: un effetto di questa dimensione
lo troveremmo significativo 8 volte su 10; uno più piccolo probabilmente no.

**`TOTAL`, impatto a gennaio 2023: 0,7 punti.** Le stime di Eurostat sono 0,04–0,18 punti, cioè da 4 a 17
volte più piccole. Un effetto di quella dimensione non si distingue dal rumore mensile dell'inflazione
croata. Il risultato più probabile è "non significativo", e la frase giusta è quella del memorandum
(sezione "Esiti croati"): il nostro intervallo contiene le stime di Eurostat ed esclude salti grandi. Con
una stima vicina a zero, l'intervallo al 95% sarebbe di circa ± 0,5 punti (1,96 × RMSE = 0,47). Non potremo dire "l'euro non ha avuto effetto".

**`TOTAL`, cumulato a dicembre 2023: 1,2 punti sul livello.** La BCE parla di al massimo circa 0,4 punti
sull'inflazione annua, cioè al massimo circa 0,4 punti sul livello dopo un anno: 3 volte sotto la soglia.
Con una stima vicina a zero potremo escludere che l'euro abbia alzato il livello dei prezzi di più di circa
0,8 punti nel primo anno (1,96 × RMSE = 0,81), non confermare un effetto della dimensione stimata da BCE ed Eurostat. Con Bai e Wang o Bai e Ng (3,0 punti) si
vede molto meno.

**`TOTAL`, cumulato a dicembre 2025: 2,5 punti sul livello** (in media circa 0,07 punti al mese). Anche un
effetto persistente della dimensione di Eurostat resterebbe sotto la soglia. Con Bai e Wang e Bai e Ng
(10–12 punti) il cumulato a tre anni è quasi inutilizzabile come test: il loro ruolo è l'effetto medio con
il suo intervallo, non il cumulato.

**`CP111` (Food and beverage serving services: ristoranti, bar, caffè e mense).**
- All'impatto l'effetto minimo rilevabile è circa **0,9–1,0 punti in un solo mese**. Se l'arrotondamento
  dei prezzi nei menu ha prodotto a gennaio 2023 un salto di qualche punto, il test lo vede. È l'unico
  caso in cui un effetto plausibile può superare la soglia. Quanto fossero grandi i salti dei ristoranti
  nei changeover precedenti è ancora da verificare (memorandum, sezione "Esiti croati"): è il numero da trovare per dire
  se la potenza basta.
- Sul cumulato serve un effetto grande: 3,2–3,5 punti dopo un anno, e a tre anni 6 punti con il benchmark,
  7,5 con FarmTreat, 11 con Bai e Wang.
- Per `CP111` non abbiamo un riferimento ufficiale nella tabella: la riga Eurostat è solo per `TOTAL`.

**In sintesi.** Su `TOTAL` possiamo escludere effetti grandi ma non vedere effetti della dimensione
stimata da Eurostat: un risultato nullo è il più probabile ed è informativo se presentato così. Su `CP111`
possiamo vedere un salto di circa un punto o più a gennaio 2023, non effetti piccoli o graduali.
