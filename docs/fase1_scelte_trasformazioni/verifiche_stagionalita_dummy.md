# Destagionalizzazione, break, dummy e standardizzazione: decisioni (16 ottobre 2026)

Verifiche per la Sezione 5.5 del memorandum. Script (da lanciare dalla cartella principale):

```
pip install numpy pandas pyreadr matplotlib
python3 python/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.py   # Canova-Hansen, ricerca di shock, test sui break
python3 python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py    # standardizzazione + grafici
Rscript R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R        # cross-validation (circa 2 minuti)
```

Risultati in `output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/`, grafici in
`output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_*.png`.

| Questione | Decisione |
|---|---|
| Destagionalizzazione | log-differenze mensili meno la media di ogni mese di calendario, su TOTAL, CP111 e controlli |
| TOTAL | due set di medie mensili (2005-2012 e 2013-2022), break solo nella forma della stagionalità |
| CP111 | un set di medie; impulso a gennaio 2017 (IVA), mese escluso anche dalla media dei gennaio; niente gradino |
| Altre dummy | nessuna |
| Standardizzazione dei controlli | sì |

Regola: un break o una dummy entrano solo se un test sul pre è significativo o se c'è un
evento documentato, solo croato e ben visibile nei dati.

---

## 1. Destagionalizzazione

Per ogni serie si calcola yₜ = 100·(log Pₜ − log Pₜ₋₁) e a ogni mese si toglie la media del
suo mese di calendario. Medie croate solo sul pre (fino a dicembre 2022), medie dei controlli
su tutto il campione (non sono trattati).

- **La stagionalità è deterministica** (test di Canova-Hansen, sotto): togliere le medie
  mensili, cioè regredire su 12 dummy mensili, è il trattamento corretto.
- **Niente differenze stagionali (Δ12):** sovra-differenziano. L'autocorrelazione al
  ritardo 12 di Δ12 y è −0,27 per TOTAL e −0,23 per CP111, significativa (banda ±0,14).
- **Anche su TOTAL, non solo su CP111:** i fattori sono stimati su controlli
  destagionalizzati. Una serie croata stagionale confonderebbe i saldi di gennaio con
  l'effetto dell'euro, che si misura proprio a gennaio 2023.
- **Solo pre croato e niente X-13:** così gennaio 2023 non entra nella sua stessa media e
  non si usano dati del post.

Test di Canova-Hansen (H0: stagionalità deterministica stabile; valore critico al 5%: 2,75):

| Serie | Campione | L |
|---|---|---|
| TOTAL | 2005-2022, un set di medie | 2,92 con i fattori: **rifiutata** |
| TOTAL | 2005-2012 / 2013-2022 | 1,56 / 2,14 |
| TOTAL | 2005-2022 con il break 2013 | 1,12 |
| CP111 | 2005-2022, un set di medie | 2,20 |

## 2. Break stagionale di TOTAL nel 2013

**Decisione.** Due set di 12 medie mensili (2005-2012 e 2013-2022). A ciascun set si toglie
la sua media e si aggiunge la crescita media di tutto il 2005-2022. In questo modo il break
cambia quali mesi sono cari o economici, ma non la crescita media del controfattuale.

- **La forma cambia:** Canova-Hansen rifiuta con un solo set e non rifiuta con il break;
  il test F del memorandum vale 6,3 con massimo nel 2013; nella cross-validation a 1 mese
  due set prevedono meglio di uno in tutti i casi.
- **La crescita media non cambia:** il test per un cambio di livello nel 2013 (sup-F di
  Andrews) vale 6,94, sotto la soglia del 10% (7,17).
- **CP111:** Canova-Hansen non rifiuta mai, quindi basta un set di medie.

**Cosa è successo** (spiegazione economica; il DZS non documenta rotture metodologiche).
Contributo medio di ogni divisione alla variazione di TOTAL, in punti percentuali:

| | Gennaio 2005-12 | Gennaio 2013-22 | Luglio 2005-12 | Luglio 2013-22 |
|---|---|---|---|---|
| Abitazione ed energia | +0,18 | −0,03 | +0,08 | +0,02 |
| Trasporti | +0,09 | −0,04 | +0,05 | +0,04 |
| Alimentari | +0,44 | +0,36 | −0,35 | −0,03 |
| Abbigliamento (saldi) | −0,54 | −0,56 | −0,57 | −0,55 |
| Ristoranti e servizi di alloggio | +0,01 | +0,01 | +0,32 | +0,54 |
| **TOTAL** | **+0,38** | **−0,15** | **−0,25** | **+0,32** |

- **Gennaio:** fino al 2010-11 i prezzi amministrati (elettricità, gas, riscaldamento,
  tariffe, accise) salivano a inizio anno. Dopo l'ingresso nell'UE e la liberalizzazione
  dell'energia vengono aggiornati in altri mesi (es. maggio 2012, aprile 2022). I saldi
  pesano uguale nei due periodi.
- **Luglio:** sale per alimentari e ristoranti e servizi di alloggio, cioè per il turismo.

Frase per il memorandum: *"Dal 2013 la stagionalità croata cambia: scompare l'aumento di
gennaio dei prezzi amministrati e cresce il picco estivo legato al turismo. Per questo le
medie mensili di TOTAL si calcolano separatamente per 2005-2012 e 2013-2022."*

## 3. Dummy

Ricerca degli shock: t di un impulso in ogni mese della regressione pre. Soglia di
Bonferroni al 5% su 216 mesi = 3,71.

**CP111: impulso a gennaio 2017, niente gradino.**
- Il 1° gennaio 2017 l'IVA sulla ristorazione passa dal 13% al 25%: evento documentato e
  solo croato, evidentissimo nei dati (+1,87% nel mese, t = 6,7).
- Senza impulso lo shock sporcherebbe i **caricamenti croati, la costante e la media dei
  gennaio** (non i fattori, che si stimano solo sui controlli). La media dei gennaio
  passerebbe da 0,13 a 0,23 e l'effetto a gennaio 2023 risulterebbe più basso di circa 0,1
  punti. Per questo gennaio 2017 si esclude anche dalla media dei gennaio.
- Il **gradino dal 2013 si toglie**:
  - non è significativo (t = 1,5; sup-F 4,0-5,7 contro una soglia di 8,85);
  - rispetto alla mediana dei 25 paesi, i ristoranti croati non accelerano nel 2013 (divario
    −0,44 nel 2006-12, −0,47 nel 2013-16): la crescita "più alta" viene dal 2017 (IVA) e
    dal 2022;
  - non c'è un evento che lo spieghi;
  - la cross-validation non lo giustifica: le classifiche si invertono tra gruppi e
    divisioni, perché a 12 e 36 mesi gli errori sono dominati dall'inflazione del 2022.

**TOTAL: nessuna dummy.**

| Mese | Evento | t |
|---|---|---|
| marzo 2012 | IVA ordinaria 23 → 25% | 2,2 |
| maggio 2012 | tariffe di elettricità (+20%) e gas (+22%) | 3,0-3,5 (sotto soglia) |
| gennaio 2017 | IVA ristorazione: i ristoranti pesano il 5,5% di TOTAL | 0,9 |
| aprile 2022 | prezzi regolati di gas ed elettricità | 4,3-4,7 |

Aprile 2022 supera la soglia, ma è il modo in cui la Croazia ha trasmesso lo shock
energetico europeo, non uno shock solo croato: non si corregge.

**Controlli: nessuna dummy.** Servono solo a stimare i fattori e non sono trattati.

## 4. Standardizzazione dei controlli

**Decisione:** ogni controllo ha media 0 e varianza 1 prima della PCA e del lasso. Le serie
croate non si standardizzano, così l'effetto resta in punti percentuali.

Stessa unità non vuol dire stessa variabilità. Senza standardizzare la PCA insegue le poche
serie più volatili:

| | Standardizzati | Non standardizzati |
|---|---|---|
| Serie che contano davvero nei fattori 1/2/3 (gruppi, su 1.113) | 326 / 294 / 181 | 23 / 15 / **1** |
| Primo fattore delle divisioni | alimentari, mobili, ristoranti... | 92% abbigliamento |
| Numero di fattori (Bai e Ng), gruppi / divisioni | 3 / 2 | 15 / 13 |
| R² di TOTAL nel pre, gruppi / divisioni | 0,43 / 0,53 | 0,00 / 0,00 |
| R² di CP111 nel pre, gruppi / divisioni | 0,43 / 0,44 | 0,01 / 0,02 |
| Errore di previsione a 36 mesi, CP111 (gruppi) | 2,1 | 6,3 |

Le deviazioni standard dei gruppi vanno da 0,04 (affitti tedeschi) a 11,8: un rapporto di
270 a 1. Il 5% delle serie più volatili fa il 49% della varianza.

![Esempi](../../output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_1_esempi.png)

![Deviazioni standard](../../output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_2_dev_standard.png)

![Composizione dei fattori](../../output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_5_composizione_fattori_divisioni.png)

Il primo fattore standardizzato (blu) mostra lo shock energetico 2021-22, un motore europeo
vero; quello non standardizzato (arancione) è rumore stagionale di poche voci.

![Primo fattore](../../output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/figure/standardizzazione_6_primo_fattore.png)

## 5. Nota su gruppi o divisioni

Anche la stagionalità dei controlli cambia nel tempo: Canova-Hansen la rifiuta nel 30%
delle divisioni (soprattutto abbigliamento e ristoranti e servizi di alloggio). Ai gruppi questo
cambiamento finisce in due dei fattori, alle divisioni quasi no: un argomento in più per le
divisioni.

## Fonti

- Aprile 2022: [Lider](https://en.lider.media/2022/03/31/from-april-1-gas-prices-will-increase-by-an-average-of-16-percent-electricity-by-an-average-of-9-6-percent),
  [Total Croatia News](https://total-croatia-news.com/lifestyle/croatian-electricity-prices/)
- Maggio 2012: [HEP, conference call del 2 maggio 2013](https://www.hep.hr/UserDocsImages/dokumenti/odnosi-s-investitorima/prezentacije/HEP_Transcript_to_02May2013_Conference_Call_PDF.pdf),
  [tportal](https://www.tportal.hr/biznis/clanak/cacic-cijena-struje-ce-porasti-vise-od-13-5-posto-20120410)
- IVA sulla ristorazione 2017: [Total Croatia News](https://total-croatia-news.com/news/business/cafes-and-restaurants-complain-about-vat-increase/),
  [CROSBI](https://www.bib.irb.hr/1035845)
