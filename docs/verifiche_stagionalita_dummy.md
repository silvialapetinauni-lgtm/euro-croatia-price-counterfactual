# Verifiche di Sara e Memi sulle trasformazioni (memorandum, Sezione 5.5)

Script: [`python/verifiche_stagionalita_dummy.py`](../python/verifiche_stagionalita_dummy.py)
(Python: numpy, pandas, pyreadr). Dati: `data/raw/hicp_minr_I25.rds` e `data/raw/hicp_iw.rds`.
Output completo: [`output/tables/verifiche_stagionalita/verifiche_stagionalita_dummy.txt`](../output/tables/verifiche_stagionalita/verifiche_stagionalita_dummy.txt);
test sui singoli controlli in `output/tables/verifiche_stagionalita/ch_controlli_*.csv`.

Dalla cartella principale del progetto:

```
pip install numpy pandas pyreadr
python3 python/verifiche_stagionalita_dummy.py
```

Solo pre croato (2005-2022). I controlli sono usati su tutto il campione, come
nel memorandum. Fattori: PCA sui controlli destagionalizzati e standardizzati
(gruppi k = 3, divisioni k = 2).

## 1. Stagionalità: test di Canova-Hansen

H0 = stagionalità deterministica stabile (12 dummy mensili fisse). Il test è
fatto sulle variazioni mensili del log, con costante, y(t-1) e 11 termini
trigonometrici, eventualmente con i fattori. Errori Newey-West con m = T^(1/3)
e m = 12. Valore critico del test congiunto (11 gl): 2,75 al 5%.

| Serie | Campione | L congiunto | Frequenze singole rifiutate al 5% |
|---|---|---|---|
| TOTAL | 2005-2022, un set | 2,72 (10%); 2,92 con i fattori (5%) | π/6, π/2, 2π/3 |
| TOTAL | 2005-2012 | 1,56 | nessuna |
| TOTAL | 2013-2022 | 2,14 | π/2, 2π/3 |
| TOTAL | 2013-2018 | 1,71 | nessuna |
| TOTAL | 2005-2022 con break 2013 | 1,12 | nessuna |
| CP111 | 2005-2022, un set | 2,20 (1,99 con fattori e dummy) | solo 5π/6 |
| CP111 | 2005-2012 / 2013-2022 | 1,66 / 1,35 | π (solo 2005-12) / nessuna |

- **TOTAL.** Con un solo set di medie la stabilità è rifiutata. Con il break del
  2013 non è rifiutata. Il trattamento "dummy stagionali con un break" è quindi
  coerente con il test. Dopo il 2013 resta un'instabilità alle frequenze π/2 e
  2π/3, che sparisce fermandosi al 2018: è il luglio "turistico" dal 2019 già
  segnalato nel memorandum. La robustezza senza giugno-settembre va tenuta.
- **CP111.** Il test congiunto non rifiuta mai: basta un solo set di medie. Su 6
  frequenze per campione qualche rifiuto isolato è atteso per caso.
- **Differenze stagionali (Δ12) da scartare.** L'ACF al ritardo 12 di Δ12 y è
  −0,27 per TOTAL e −0,23 per CP111, cioè negativa e significativa (banda
  ±0,14): segno di sovra-differenziazione. I residui della destagionalizzazione
  del memorandum hanno un'ACF al ritardo 12 di 0,07 e 0,04, dentro la banda.
- **Controlli.** Con una sola stagionalità rifiuta il 30% delle divisioni
  (abbigliamento 80% dei paesi, ristoranti e alloggi 76%, ricreazione 64%) e il
  24% dei gruppi. Con un break nel 2013 non rifiuta nessuna divisione. Ai
  gruppi la stagionalità che cambia finisce nei fattori 2 e 3 (F della
  stagionalità che cambia = 37 e 21); alle divisioni quasi no (0,4 e 2,0).

## 2. Dummy: a chi vanno applicate

Ricerca degli outlier nei residui della regressione pre: t dell'impulso mese per
mese, soglia di Bonferroni al 5% su 216 mesi = 3,71. I risultati sono gli
stessi con i fattori ai gruppi e alle divisioni.

**CP111**
- **Gennaio 2017 (IVA 13→25%): t = +6,7.** Impulso confermato.
- **Gradino dal 2013: non supportato.** Nella regressione pre t = 1,5; il
  sup-F di Andrews per un break nella costante vale 4,0 e 5,7, contro un
  valore critico al 5% di 8,85. Rispetto alla mediana dei 25 paesi, il
  divario di inflazione annua dei ristoranti croati è −0,44 nel 2006-12 e
  −0,47 nel 2013-16: nel 2013 non cambia nulla. Il divario sale a +4,24 nel
  2017 (IVA trasmessa in più mesi: gennaio +1,87, febbraio +1,20, giugno
  +1,63; t di febbraio e giugno 4,1 e 5,2) e a +7,1 nel 2022. Il "gradino"
  sembra quindi la trasmissione dell'IVA 2017 più il 2022.
- **Cross-validation (replica semplificata della v2.8, PCR, 25 origini senza
  il 2017 nelle finestre di previsione):**

  | Specificazione | RMSE h = 1 / 12 / 36 |
  |---|---|
  | memorandum: gradino + impulso a gennaio 2017 | 0,28 / 1,21 / 2,67 |
  | nessuna dummy | 0,28 / 1,09 / 2,06 |
  | senza gradino, gen/feb/giu 2017 fuori | 0,29 / 1,07 / 1,58 |
  | senza gradino, tutto il 2017 fuori | 0,29 / 1,07 / 1,53 |
  | gradino, tutto il 2017 fuori | 0,29 / 1,15 / 1,64 |

  Tolto il 2017, il gradino non serve. Sulle 61 origini il gradino riduce
  ancora la distorsione, ma lo fa nelle finestre che devono prevedere
  l'IVA 2017, che per l'ipotesi H3 non sono informative.
- **Proposta:** al posto di "gradino + impulso a gennaio" si esclude dalla
  stima tutto il 2017, l'anno dopo il cambio dell'IVA (12 impulsi, mesi tolti
  anche dalle medie stagionali). È una regola fissata in anticipo, senza mesi
  scelti guardando i dati. Effetto sul controfattuale rispetto al memorandum:
  −0,38 punti a 12 mesi e −1,30 a 36. Il controfattuale scende, quindi
  l'effetto stimato sale: va dichiarato.

**TOTAL**
- **Nessun gradino.** Con i due set di medie il sup-F vale 1,6 e 2,0.
- **Nessun impulso a gennaio 2017.** Il peso di CP111 è il 5,5%, il contributo
  è circa 0,09 punti e t = 0,9.
- **Aprile 2022: t = +4,3 / +4,7, oltre la soglia di Bonferroni.** Viene da
  abitazione ed energia (CP04, +0,77), alimentari (+0,42) e ristoranti e
  alberghi (+0,35). È probabilmente l'adeguamento dei prezzi regolati
  dell'energia (fonte HERA/Governo da verificare). Pesa molto: con l'impulso
  il controfattuale scende di 0,75 punti a 12 mesi e di 1,47 a 36, perché
  cambia il caricamento sul fattore dell'energia. Non è uno shock
  idiosincratico pulito: è il modo e il momento in cui la Croazia ha
  trasmesso lo shock energetico europeo. Proposta: niente impulso nella
  specificazione principale, che è la scelta conservativa; impulso in
  robustezza e da discutere nel testo. CP111 ad aprile 2022 ha t = 3,5–3,7,
  stessa raccomandazione.
- **Maggio 2012: t = 3,0–3,55, sotto soglia.** Viene da CP04, probabilmente
  il prezzo dell'elettricità. Effetto sul controfattuale circa 0: non si
  corregge.
- **IVA ordinaria marzo 2012 (23→25%): t = 2,2 in TOTAL.** Non serve.

**Controlli:** nessuna dummy. Servono solo a stimare i fattori e non sono
trattati.
