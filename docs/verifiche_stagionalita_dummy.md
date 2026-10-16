# Verifiche su stagionalità, dummy e standardizzazione (memorandum, Sezione 5.5)

Tre questioni aperte: (1) come togliere la stagionalità; (2) a quali serie croate
aggiungere dummy (impulsi o gradini); (3) se standardizzare i controlli prima della
PCA anche se hanno tutti la stessa unità di misura.

## Come rifare tutto

Dalla cartella principale del progetto:

```
pip install numpy pandas pyreadr matplotlib
python3 python/verifiche_stagionalita_dummy.py      # Canova-Hansen, outlier, sup-F, controfattuale
python3 python/verifiche_standardizzazione.py       # standardizzazione + figure
Rscript R/05_cv_dummy_standardizzazione.R           # cross-validation ufficiale (circa 2 minuti)
```

| Output | Contenuto |
|---|---|
| [`output/tables/verifiche_stagionalita/verifiche_stagionalita_dummy.txt`](../output/tables/verifiche_stagionalita/verifiche_stagionalita_dummy.txt) | Canova-Hansen, outlier, sup-F, effetto delle dummy sul controfattuale |
| [`output/tables/verifiche_stagionalita/cv_sintesi.txt`](../output/tables/verifiche_stagionalita/cv_sintesi.txt) | Cross-validation ufficiale: tutte le specificazioni, standardizzazione sì/no |
| `output/tables/verifiche_stagionalita/cv_rmse.csv`, `cv_errori.csv` | RMSE e singoli errori della CV |
| [`output/tables/verifiche_stagionalita/standardizzazione.txt`](../output/tables/verifiche_stagionalita/standardizzazione.txt) | Dispersione, PCA standardizzata e no, concentrazione dei fattori |
| `output/tables/verifiche_stagionalita/ch_controlli_*.csv` | Canova-Hansen su ognuno dei controlli |
| `output/figures/standardizzazione_*.png` | Figure (sotto) |

Note sulla CV: è lo stesso schema di `R/04_confronto_livelli.R` (61 origini da dicembre
2014 a dicembre 2019, finestra crescente, controlli destagionalizzati, standardizzati e
PCA fino alla fine della finestra di previsione, Croazia solo fino all'origine). Errore
sul log-livello a h = 1, 12, 36. k di Bai e Ng: gruppi 3, divisioni 2. Per CP111 si
riportano tre insiemi di finestre: tutte (61); senza gennaio 2017 da prevedere (49, la
definizione della v2.8); senza nessun mese del 2017 da prevedere (38).

---

## Conclusione in breve

| Questione | Decisione | Motivo principale |
|---|---|---|
| Come destagionalizzare | log-differenze mensili meno la media di ogni mese di calendario; **niente Δ12** | Canova-Hansen: stagionalità deterministica |
| A chi | TOTAL, CP111 e tutti i controlli | i fattori sono costruiti su dati destagionalizzati |
| TOTAL | **break del 2013 solo nella forma della stagionalità** (12 medie per periodo, livello medio unico) | forma: test significativi; livello: nessun test significativo |
| CP111 | **un solo set di medie; impulso a gennaio 2017 (fuori anche dalla media dei gennaio); niente gradino** | IVA 2017: t = 6,7 e documentata; gradino: nessun test significativo |
| Altre dummy | nessuna, né a TOTAL né ai controlli | aprile 2022 in robustezza (motivi sotto) |
| Standardizzazione | **sì**, media 0 e varianza 1 per ogni controllo | senza, i fattori li fanno 1-25 serie molto volatili e la CV peggiora |

La regola che lega le scelte: **un break o una dummy entrano solo se un test sul pre li
rifiuta in modo significativo o se c'è un evento documentato, solo croato e ben visibile**.
La CV a 12 e 36 mesi non riesce a scegliere tra le specificazioni, perché le classifiche
si invertono tra gruppi e divisioni e tra insiemi di finestre: gli orizzonti lunghi delle
ultime origini sono dominati dall'inflazione del 2022 (distorsioni fino a 4 punti). La CV a
h = 1, che misura solo la stagionalità, è invece chiara.

La regola è simmetrica: per TOTAL alza il controfattuale (effetto più piccolo), per CP111
lo abbassa (effetto più grande). Non è stata scelta per ottenere un effetto più grande.

---

## 1. Destagionalizzazione: test di Canova-Hansen

H0: stagionalità deterministica stabile (12 dummy mensili fisse). H1: stagionalità che
cambia o radice unitaria stagionale. Il test usa la variazione mensile del log, con
costante, y(t-1) e 11 termini trigonometrici. Errori di Newey-West. Valore critico al 5%
del test congiunto: 2,75.

| Serie | Campione | L congiunto | Frequenze rifiutate al 5% |
|---|---|---|---|
| TOTAL | 2005-2022, una stagionalità | 2,72 (10%); **2,92 con i fattori (5%)** | π/6, π/2, 2π/3 |
| TOTAL | 2005-2012 | 1,56 | nessuna |
| TOTAL | 2013-2022 | 2,14 | π/2, 2π/3 |
| TOTAL | 2013-2018 | 1,71 | nessuna |
| TOTAL | 2005-2022 con il break 2013 | **1,12** | nessuna |
| CP111 | 2005-2022, una stagionalità | 2,20 | solo 5π/6 |
| CP111 | 2005-2012 / 2013-2022 | 1,66 / 1,35 | π / nessuna |

- **Il metodo del memorandum è quello giusto.** La stagionalità è deterministica, quindi
  togliere le medie mensili (cioè regredire su 12 dummy mensili) è il trattamento corretto.
- **Δ12 è da scartare.** L'ACF al ritardo 12 di Δ12 y vale −0,27 per TOTAL e −0,23 per
  CP111, fuori dalla banda di ±0,14: è il segno di una sovra-differenziazione. Dopo la
  destagionalizzazione del memorandum l'ACF al ritardo 12 vale +0,07 e +0,04, dentro la banda.
- **TOTAL: la forma della stagionalità cambia nel 2013.** Tre prove: Canova-Hansen rifiuta
  con una stagionalità e non rifiuta con il break; il test F del memorandum vale 6,3; nella
  CV a h = 1 i due set di medie battono un set in ogni caso (0,22-0,26 contro 0,27-0,30).
- **CP111: una sola stagionalità basta.**
- **Rischio estivo per TOTAL confermato.** Le frequenze π/2 e 2π/3 sono rifiutate dopo il
  2013 e non lo sono fermandosi al 2018. È il luglio "turistico" dal 2019: la robustezza
  senza i mesi da giugno a settembre resta.
- **Controlli.** Rifiuta il 30% delle divisioni (abbigliamento nell'80% dei paesi, ristoranti
  e alloggi nel 76%) e il 24% dei gruppi. Con un break nel 2013 non rifiuta nessuna
  divisione. Ai gruppi questa stagionalità che cambia finisce nei fattori 2 e 3 (F = 37 e
  21); alle divisioni quasi no (F = 0,4 e 2,0). È un argomento in più a favore delle divisioni.

### Il break di TOTAL: forma sì, livello no

I due set di medie del memorandum cambiano due cose insieme:
- **la forma**, cioè quale mese è caro o economico (gennaio da +0,34 a −0,17);
- **il livello**, cioè la crescita media mensile: dopo il 2013 il controfattuale cresce al
  ritmo del 2013-2022 invece che a quello del 2005-2022.

| Test sul pre | Esito |
|---|---|
| forma (Canova-Hansen, F a 11 restrizioni, CV a h = 1) | significativo |
| livello, dati i fattori (sup-F di Andrews su TOTAL con la sola forma separata) | 6,94 con i gruppi, 4,98 con le divisioni; valori critici 7,17 (10%) e 8,85 (5%), Andrews (1993): **non significativo** |
| CV a h = 12 e 36 | non decide: con le divisioni il livello unico è migliore, con i gruppi peggiore |

Quindi si separano 12 medie per periodo, ma il livello medio resta quello di tutto il pre
(`due_set_solo_forma`). Effetto sul controfattuale rispetto al memorandum: +0,36 punti a 12
mesi e +1,16 a 36. Il controfattuale sale, quindi l'effetto stimato su TOTAL scende.
Robustezza: la versione del memorandum (forma e livello).

---

## 2. Dummy: a chi vanno applicate

Ricerca degli outlier: t dell'impulso mese per mese nella regressione pre. Soglia di
Bonferroni al 5% su 216 mesi = 3,71. I risultati sono uguali con i fattori ai gruppi e alle
divisioni.

### CP111

| Verifica | Esito |
|---|---|
| Impulso gennaio 2017 (IVA ristorazione 13 → 25%) | **t = +6,7**; evento documentato |
| Febbraio e giugno 2017 | t = +4,1 e +5,2 (l'IVA passa ai prezzi in più mesi) |
| Gradino dal 2013, t nella regressione pre | 1,5 |
| Break nella costante, sup-F | 3,96 (gruppi) e 5,68 (divisioni): **non significativo** |
| Divario dell'inflazione annua dalla mediana dei 25 paesi | 2006-12: −0,44; 2013-16: −0,47; 2017: +4,24; 2018-21: +0,02; 2022: +7,09 |

- **Il gradino non ha base.** Non è significativo nel campione, non c'è un evento che lo
  spieghi e nel 2013 i ristoranti croati non accelerano rispetto all'Europa. La crescita
  "più alta dal 2013" viene dal 2017 (IVA) e dal 2022.
- **La CV ufficiale non lo salva.** Con le finestre della v2.8 (senza gennaio 2017 da
  prevedere), PCR con il k di Bai e Ng, RMSE a h = 12 / h = 36:

  | Specificazione | Divisioni | Gruppi |
  |---|---|---|
  | memorandum: gradino + gen. 2017 | 1,09 / **2,27** | **1,10** / 2,09 |
  | solo gen. 2017 | 1,01 / 2,89 | 1,14 / 1,98 |
  | gen + feb + giu 2017 | 1,05 / 3,30 | 1,23 / 2,28 |
  | tutto il 2017 fuori | 1,06 / 3,36 | 1,25 / 2,35 |
  | nessuna dummy | **0,95** / 2,99 | 1,12 / **1,91** |

  Nessuna specificazione vince ovunque. A h = 1 sono tutte uguali (0,32-0,33).
- **Basta l'impulso di gennaio.** Escludere altri mesi del 2017 (febbraio, giugno o tutto
  l'anno) peggiora la CV ufficiale quasi ovunque. La replica semplificata del primo giro,
  con i fattori fissi su tutto il campione, aveva suggerito il contrario; la CV ufficiale,
  con i fattori ricalcolati a ogni finestra, non lo conferma.
- **Decisione:** impulso a gennaio 2017, mese escluso anche dalla media dei gennaio, niente
  gradino. Effetto sul controfattuale rispetto al memorandum: −0,29 punti a 12 mesi e
  −0,93 a 36 (effetto stimato più grande). Robustezza: la versione del memorandum con il
  gradino.
- **Motivazione da scrivere:** lo shock dell'IVA è solo croato e documentato. Senza
  impulso sporcherebbe i **caricamenti, la costante e la media dei gennaio croati**, non i
  fattori, che si stimano solo sui controlli. La media dei gennaio passerebbe da 0,13 a 0,23
  e il gennaio 2023 controfattuale salirebbe di circa 0,1-0,14 punti.

### TOTAL

| Candidato | t | Controfattuale (h = 12 / 36) | Decisione |
|---|---|---|---|
| Gennaio 2017 (IVA ristorazione) | +0,9 | 0 | no: CP111 pesa il 5,5%, il contributo è circa 0,09 punti |
| Marzo 2012 (IVA ordinaria 23 → 25%) | +2,2 | – | no |
| Maggio 2012 (elettricità +20%, gas +22%; fonti sotto) | +3,0 / +3,55 (sotto Bonferroni) | 0 | no: la CV non migliora |
| **Aprile 2022 (gas e elettricità regolati; fonti sotto)** | **+4,3 / +4,7** | −0,75 / −1,47 | **no nella stima principale, sì in robustezza** |

- **Aprile 2022.** È il mese anomalo più forte e la causa è documentata. Dal 1° aprile 2022
  HERA ha aumentato il prezzo del gas per le famiglie e quello dell'elettricità è salito di
  circa il 9,6%, mentre l'IVA sul gas scendeva dal 25% al 5%. La scomposizione per divisione
  lo conferma: abitazione ed energia +0,77, alimentari +0,42, ristoranti e alberghi +0,35.
  - Non è uno shock solo croato: è il momento in cui la Croazia, con i prezzi regolati, ha
    trasmesso lo shock energetico europeo. Un impulso toglierebbe una parte vera della
    reazione croata al fattore energia (il caricamento sul primo fattore passa da −0,242 a
    −0,213).
  - Nessuna finestra della CV contiene aprile 2022 nella stima, quindi la CV non può
    giudicarlo.
  - Senza impulso la stima è prudente; con l'impulso l'effetto salirebbe di circa 0,75
    punti a 12 mesi. Va nella tabella di robustezza. Vale lo stesso per CP111 (t = 3,5-3,7).
- **Da notare per il post.** L'IVA sul gas al 5% valeva da aprile 2022 a marzo 2023 e poi è
  salita al 13%. Ad aprile 2023 c'è quindi un cambio di IVA solo croato sull'energia. Non
  tocca gennaio 2023 (H3), ma va citato quando si discute il percorso mese per mese di
  TOTAL nel 2023.

### Controlli

Nessuna dummy: servono solo a stimare i fattori e non sono trattati.

---

## 3. Standardizzazione dei controlli: sì

Tutte le serie sono in punti percentuali al mese, ma la loro variabilità è molto diversa.
La PCA cerca le direzioni di massima varianza: senza standardizzare, i fattori li fanno le
poche serie più volatili.

**Figura 1: stessa unità, variabilità molto diversa.** Nel grafico centrale gli affitti
sono una linea piatta; dopo la standardizzazione pesano come le altre voci.

![Esempi](../output/figures/standardizzazione_1_esempi.png)

**Figura 2: dispersione delle deviazioni standard.** Ai gruppi va da 0,04 (affitti
tedeschi) a 11,8 (DE_CP082): un rapporto di 270 a 1. Il 5% delle serie più volatili fa il
49% della varianza totale.

![Deviazioni standard](../output/figures/standardizzazione_2_dev_standard.png)

![Volatilità per divisione](../output/figures/standardizzazione_3_volatilita_divisioni.png)

**Figura 3: varianza spiegata.** Senza standardizzare i primi fattori "spiegano" di più, ma
solo perché inseguono le serie più volatili.

![Varianza spiegata](../output/figures/standardizzazione_4_varianza_spiegata.png)

**Figura 4: chi fa i fattori.** Numero effettivo di serie che pesano in un fattore:

| Controlli | Fattore | Standardizzati | Non standardizzati |
|---|---|---|---|
| gruppi (1.113) | 1 / 2 / 3 | 326 / 294 / 181 | 23 / 15 / **1** (solo DE_CP082) |
| divisioni (325) | 1 / 2 / 3 | 126 / 42 / 49 | **4** (92% abbigliamento) / 3 (istruzione) / 6 |

![Composizione dei fattori, divisioni](../output/figures/standardizzazione_5_composizione_fattori_divisioni.png)

![Composizione dei fattori, gruppi](../output/figures/standardizzazione_5_composizione_fattori_gruppi.png)

**Figura 5: primo fattore nel tempo.** Il fattore standardizzato (blu) mostra lo shock
energetico del 2021-2022 e il rientro dopo il 2023, cioè un motore europeo vero. Quello
non standardizzato (arancione) è un'oscillazione stagionale delle voci più volatili.

![Primo fattore](../output/figures/standardizzazione_6_primo_fattore.png)

**Altre verifiche:**

| Verifica | Standardizzati | Non standardizzati |
|---|---|---|
| k di Bai e Ng, gruppi / divisioni | 3 / 2 | **15 / 13** (gonfiato dalle serie volatili) |
| R² di TOTAL nel pre, gruppi k = 3 / divisioni k = 2 | 0,43 / 0,53 | **0,00 / 0,00** |
| R² di CP111 nel pre, gruppi k = 3 / divisioni k = 2 | 0,43 / 0,44 | **0,01 / 0,02** |
| CV: RMSE a h = 36, k di Bai e Ng (TOTAL, CP111), gruppi | 3,42 / 2,09 | 5,65 / 6,32 |
| CV: RMSE a h = 36, k di Bai e Ng (TOTAL, CP111), divisioni | 4,07 / 2,27 | 5,87 / 6,29 |
| CV: RMSE a h = 12 con il k migliore, media TOTAL e CP111, gruppi / divisioni | **0,72 / 0,77** | 1,00 / 0,83 |

Le correlazioni canoniche tra i due spazi dei fattori sono basse (gruppi, k = 3: 0,80, 0,68,
0,01): standardizzare o no dà fattori diversi, non solo ruotati.

**Conclusione.** La standardizzazione serve anche con la stessa unità di misura. Senza, i
fattori sono la volatilità di poche voci (abbigliamento, istruzione, una serie tedesca di
apparecchi telefonici), non movimenti comuni ai prezzi europei. Non spiegano nulla della
Croazia e prevedono peggio. Si standardizzano solo i controlli (PCA e lasso), non le serie
croate, così l'effetto resta in punti percentuali.

---

## Fonti degli eventi

- Aprile 2022: [Lider, 31 marzo 2022](https://en.lider.media/2022/03/31/from-april-1-gas-prices-will-increase-by-an-average-of-16-percent-electricity-by-an-average-of-9-6-percent);
  [Total Croatia News](https://total-croatia-news.com/lifestyle/croatian-electricity-prices/);
  [SeeNews, pacchetto da 4,8 mld di kune](https://seenews.com/news/croatia-unveils-48-bln-kuna-637-mln-euro-set-of-measures-to-offset-rise-in-energy-prices-773501)
- Maggio 2012: [HEP, conference call del 2 maggio 2013](https://www.hep.hr/UserDocsImages/dokumenti/odnosi-s-investitorima/prezentacije/HEP_Transcript_to_02May2013_Conference_Call_PDF.pdf)
  (elettricità +18,9% e gas +20% da maggio 2012);
  [tportal, aprile 2012](https://www.tportal.hr/biznis/clanak/cacic-cijena-struje-ce-porasti-vise-od-13-5-posto-20120410)
- IVA sulla ristorazione 2017: [Total Croatia News](https://total-croatia-news.com/news/business/cafes-and-restaurants-complain-about-vat-increase/);
  [CROSBI](https://www.bib.irb.hr/1035845)
