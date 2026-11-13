# Diagnostica preliminare di Bai e Wang (placebo nel tempo)

Script: `R/03_diagnostica_bai_wang.R`. Tabelle: `output/tables/diagnostica_bai_wang*.csv`.
Usa **solo dati fino a dicembre 2022**: l'effetto dell'euro resta "al buio" fino alla Fase 3.

## Cosa fa
Per 85 date di trattamento finte (gennaio 2013 – gennaio 2020, ognuna con 36 mesi di post entro il 2022):
1. fattori con PCA sui 1.113 gruppi di controllo (UE25), numero scelto con Bai e Ng (IC_p2, kmax = 15);
2. caricamenti λ(0) di ogni esito croato stimati nel pre;
3. "effetto" sul livello dei prezzi dopo 36 mesi: somma delle differenze tra serie osservata e
   controfattuale λ(0)'f_t. La media degli effetti di Bai e Wang [λ(1) − λ(0)]'f_t sul post è identica;
4. errore standard: rumore idiosincratico (Newey-West) + errore di stima di λ(0) (HAC).

A quelle date non è successo nulla, quindi ogni "effetto" stimato è rumore o distorsione.
Esiti: HICP totale e aggregati croati ponderati — paniere arrotondamento (CP111, CP131, CP096),
alloggi (CP112), altri servizi, beni senza energia, energia (CP045, CP072) — e i 46 gruppi singoli.
Trasformazioni: variazioni log a 1, 3 e 12 mesi.

## Risultati (specificazione di base, punti percentuali sul livello dopo 36 mesi)

| Esito | h | Fattori | Distorsione | Dispersione (sd) | Rifiuti al 5% | Effetto minimo rilevabile (80%) |
|---|---|---|---|---|---|---|
| Totale | 1 | 2 | −1,8 | 1,7 | 0% | **4,7** |
| Totale | 3 | 7 | −1,9 | 1,5 | 0% | 4,2 |
| Totale | 12 | 15 | −2,9 | 10,5 | 25% | 29,4 |
| Arrotondamento | 1 | 2 | 1,0 | 1,5 | 11% | **4,3** |
| Arrotondamento | 3 | 7 | 0,3 | 2,9 | 22% | 8,1 |
| Arrotondamento | 12 | 15 | 3,5 | 7,2 | 38% | 20,2 |
| Beni senza energia | 1 | 2 | −0,4 | 1,3 | 0% | **3,6** |
| Altri servizi | 1 | 2 | −2,6 | 3,0 | 0% | 8,5 |
| Alloggi | 1 | 2 | −8,4 | 12,2 | 0% | 34,2 |
| Energia | 1 | 2 | −10,3 | 10,6 | 9% | 29,6 |
| 46 gruppi singoli (mediana) | 1 | 2 | | | 2% | 15,1 |

"Rifiuti al 5%" è la quota di placebo in cui l'intervallo al 95% esclude zero: con un'inferenza
corretta dovrebbe essere circa 5%. Le 85 date si sovrappongono, quindi queste quote sono indicative.

## Varianti provate (`diagnostica_bai_wang_varianti.csv`)
- Caricamenti stimati solo sugli ultimi 60 o 96 mesi prima della data: la distorsione cambia segno da
  un esito all'altro e la dispersione aumenta. Non conviene.
- Numero di fattori fisso a 3: migliora molto le variazioni a 12 mesi (Bai e Ng ne sceglie 15, il
  massimo, perché le serie annuali sono molto persistenti), ma restano peggiori delle mensili.

## Conclusioni
1. **I dati e il metodo funzionano** per gli aggregati: con variazioni mensili il controfattuale di
   totale, paniere arrotondamento e beni sbaglia il livello a 3 anni di circa 1,5 punti (deviazione standard).
2. **Variazioni mensili (h = 1), come nel memorandum.** L'R² più alto delle variazioni annuali era
   ingannevole: fuori campione l'errore sul livello è 5–6 volte più grande. Le variazioni a 3 mesi non migliorano.
3. **Quanto ci minaccia il rumore.** Il più piccolo effetto rilevabile sul livello dopo 3 anni è circa
   4–5 punti per totale e paniere arrotondamento, 3,6 per i beni, 15 per un gruppo singolo, 30 per energia e alloggi.
   Effetti più piccoli non saranno distinguibili dal rumore.
4. **Distorsione sistematica sul totale** di circa −1,8 punti a 3 anni: anche senza euro il controfattuale
   tende a sovrastimare i prezzi croati. Va riportata e confrontata con i placebo.
5. **Inferenza.** Gli intervalli analitici sono prudenti per totale e beni (0% di rifiuti) ma troppo
   stretti per il paniere arrotondamento (11%). Conviene affiancarli all'inferenza da placebo
   (distribuzione degli effetti finti nel tempo e tra paesi), già prevista nel memorandum.
6. **Esiti da non usare come principali:** energia e alloggi (troppo rumore, tetti ai prezzi e turismo)
   e i gruppi singoli (solo in appendice).
