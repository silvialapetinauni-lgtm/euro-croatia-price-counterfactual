# Revisione finale del progetto (7 novembre 2026)

> **Documento storico.** Le correzioni delle sezioni 4 e 5 riguardavano la bozza su Overleaf e sono state
> fatte prima della consegna; il paper finale è in `paper/`. Le bozze in `paper/sezioni/` citate qui sono state
> tolte il 13 novembre 2026 (restano nella storia git). La parte sulla riproducibilità (sezioni 2–3) resta valida.

Controllo completo del repository a progetto finito: dati, codice, risultati, documenti e coerenza con il
testo su Overleaf (le tre parti incollate, Fase 1b, Fase 2 e Fase 3.1–3.4, più lo zip della Fase 4).
Nessuna stima e nessuna scelta di `docs/scelte_cv.md` è stata cambiata.

## 1. In breve

- **Riproducibilità: superata.** Tutti gli script (02–06, 04–05, 07–23, `20_persistenza.py`,
  `genera_tabelle_paper_bai_wang.R`) rilanciati da zero sui dati di `data/raw/`, in ordine: nessun errore, tutti
  i controlli interni superati, **tutti i CSV e gli RDS identici a quelli committati** (cambiano solo le date
  di esecuzione nei file `controlli_*.txt` e qualche PNG per il rendering dei font). Dettagli nella sezione 2.
- **Dati: nessun problema.** 252 mesi, 1.113 gruppi e 325 divisioni senza mancanti, 49 serie scartate
  documentate, nessuna informazione croata dopo dicembre 2022 (o dopo l'origine, nella CV) nelle stime.
- **Codice: corretto e ben controllato.** Ogni stima della Fase 3 ritrova esattamente la CV con una data
  finta (differenze ≤ 1,4·10⁻¹⁵); i controlli "post croato casuale" danno differenza zero.
- **Pre-registrazione verificabile:** il tag `scelte-congelate-2026-10-28` (commit `075f64f`) esiste sul
  remoto e precede tutte le stime; le sezioni 9, 10 e 11 di `scelte_cv.md` sono committate prima dei
  rispettivi script (commit `8730b9a` → `c646048`, `a34f85b` → `6bdd627`, `2ee1fa9` → `ea726b8`).
- **Overleaf: i numeri sono quasi tutti giusti, ma il testo non è ancora un paper.** Una cifra sbagliata
  (soglia di `TOTAL` 0,46 invece di 0,47), diverse frasi superate dalla Fase 4 (placebo di gennaio 2021,
  griglia di k fino a 20, regola dei blocchi "da approvare", robustezza estiva "prevista"), una figura con
  didascalia ed etichetta sbagliate, bibliografia quasi vuota, e mancano gli step 3.5, 3.6 e la Fase 4
  (che sono nel repository, `paper/sezioni/`). Elenco completo nella sezione 4.
- **Un punto di metodo da aggiungere al paper** (sezione 5.1): l'effetto medio di Bai e Wang e di Bai e Ng
  (0,113 al mese) ha la stessa dimensione della loro distorsione media fuori campione nella CV (0,106–0,109
  al mese) e del placebo del 2017 (0,099). È il modo più semplice di spiegare perché non va attribuito
  all'euro.

## 2. Riproducibilità

Ambiente: R 4.5 (pacchetti `data.table`, `glmnet`, `sandwich`), Python 3 (`pandas`, `matplotlib`,
`pyreadr`). Lo script di download `01_download_hicp.R` non è stato rilanciato (richiede il pacchetto
`hicp` e la rete): si è partiti dai file di `data/raw/`.

| Script | Esito | Differenze rispetto ai file committati |
|---|---|---|
| `03_trasforma_dati.R` | OK, 17/17 controlli | nessuna (tutti i file di `data/processed/` identici) |
| `02_verifica_dati.R` | OK, 30/30 controlli | nessuna (dal 9 novembre i controlli sono 29: vedi sezione 9) |
| `06_diagnostiche_fattori.R` | OK | nessuna |
| `04_confronto_livelli.R` | OK | la cartella di output `output/fase1_scelte_trasformazioni/livelli/` non era nel repository: aggiunta (vedi sezione 6) |
| `05_cv_dummy_standardizzazione.R` | OK | nessuna |
| `07_cv_previsioni.R` (3,5 minuti) | OK, controlli 2–8 | **nessuna**: 737.856 previsioni identiche (`.csv.gz` e `.rds`) |
| `08`–`12` | OK | nessuna (solo la data nei file di controllo e il PNG della scelta di k) |
| `13`–`19` | OK, tutti i controlli superati | nessuna |
| `20_persistenza.py` | OK | nessuna |
| `21`–`23` | OK, tutti i controlli superati | nessuna |
| `genera_tabelle_paper_bai_wang.R` | OK | nessuna |

Le uniche differenze nei file di testo sono la data di esecuzione, il formato di stampa della versione
più recente di `data.table` (righe `Key:` e tipi delle colonne) e alcune differenze di calcolo dell'ordine
di 10⁻¹⁴ nei controlli (per esempio 1,17·10⁻¹⁴ invece di 5,55·10⁻¹⁷), dovute a una libreria di algebra
lineare diversa. Questi file rigenerati non sono stati committati: il repository resta com'era.

## 3. Dati e codice: cosa è stato controllato

**Dati.** Fonte unica (`prc_hicp_minr`, ECOICOP v2, base 2025 = 100); completezza per paese × voce; 49 serie
dei gruppi scartate con il motivo (`elenco_serie_scartate.csv`); trasformazioni a due blocchi croati con le
medie del solo pre; controlli standardizzati su 2005–2025 (sono non trattati). I file `.csv` e `.rds` di
`data/processed/` contengono gli stessi dati (gli `.rds` servono a R, i `.csv` a Python e alla lettura):
non sono doppioni inutili.

**Fughe di informazione.** Nella CV le medie croate usano solo i mesi fino all'origine, i controlli al
massimo fino a dicembre 2022 (controllo 8 di `07`); nelle stime finali la Croazia entra solo sul pre
(controlli "post casuale" di `15` e `17`, differenza 0).

**Implementazione dei metodi.** Rivisti `07` (PCA, lasso con BIC e `standardize` esplicito, Bai e Ng
tall-wide e ristima), `14` (HAC di Newey e West con L = 4 / 3 / 4, varianza della Proposizione 1 con il
termine dei fattori, Chow, sola costante), `15` (varianza in due termini della sezione 7.2), `18`
(FarmTreat e blocchi), `21`–`23` (placebo). Formule coerenti con `scelte_cv.md` e con i paper; gli script
si fermano se un controllo fallisce. Nessun bug trovato.

**Piccole cose (non cambiano nessun numero).**
- `R/utils.R`: tre funzioni mai usate da nessuno script → tolto (sezione 6).
- `R/config.R`: `placebo_dates` (gennaio 2018 e 2021) è superato dalla sezione 9 di `scelte_cv.md` ed è
  usato solo in un controllo di `02`; `last_pre_anticipation` ed `excluded_aggregates` non sono usati.
  Lasciati con un commento, per non cambiare l'output di `02`.
- Commenti sui tempi: `07` dice "circa 3 minuti", il README "circa 5": sono circa 3,5.

## 4. Coerenza con Overleaf

Ho confrontato ogni numero del testo incollato con gli output. **Numeri verificati e giusti:** Tabelle
"break" e "R²" della Fase 1b; forza dei fattori, correlazione dei residui, stabilità dei caricamenti e
rapporto tra autovalori (1b.4); tabelle della CV di `TOTAL` e `CP111`, scelta di k (k ± 1), lasso,
effetto minimo rilevabile (Fase 2); Bai e Wang (std e nostd, impatto), Bai e Ng (ρ, effetto medio, quota
della varianza), FarmTreat (impatto, cumulati, effetto medio, lasso), benchmark OLS (fit e coefficienti);
tutte le tabelle della Fase 4 (zip).

### 4.1 Errori da correggere

| # | Dove (Overleaf) | Problema | Correzione |
|---|---|---|---|
| 1 | Fase 2, Tabella `tab:thresholds` | Soglia di `TOTAL` con FarmTreat **0,46** | **0,47** (1,96 × 0,239 = 0,468; così in `scelte_cv.md` sez. 5, memorandum e `results.tex`). Aggiungere le righe mancanti di `TOTAL`: benchmark 0,51 (effetto minimo 0,74), Bai e Wang 0,46 (0,455; effetto minimo 0,65) |
| 2 | Fase 1b, figura `scree_controlli.png` | Didascalia e `\label{fig:seasonal}` copiate dalla figura precedente: due figure con la stessa etichetta, e il testo cita `fig:scree`, che non esiste ("Figure ??") | `\caption{Scree plot of the control panels, 2005--2025 ...}` e `\label{fig:scree}` |
| 3 | Fase 1b, 1b.4 ("Regime change") | "The placebo treatment in January 2021 ... address this risk": il placebo di gennaio 2021 **non è stato fatto** (sostituito da gennaio 2017, sezione 9 di `scelte_cv.md`) | "The constant-only specification and the placebo in space address this risk" (vedi 5.3) |
| 4 | Fase 2, 2.1 e 2.2 | "we keep 20 factors from groups", "every k = 1, …, 20" per PCR e FarmTreat | griglia **k = 1, …, 40** (step 2.5; `cv_k_max = 40`); la parte di Silvia lo dice già |
| 5 | Fase 2, elenco dei metodi (2.2) | Il punto su Bai e Ng è **dentro un commento** (ripetuto 4 volte): nel PDF l'elenco dei metodi non contiene Bai e Ng | togliere i `%` dal blocco "(A)" una volta sola e cancellare le tre copie |
| 6 | Fase 2, controlli di Bai e Ng | "zero difference on all 368,928 rows": è il numero di righe con la griglia 1–20 | "on all forecasts (737,856 rows with the grid k = 1, …, 40)" |
| 7 | Fase 3.2 (FarmTreat), Step 6 | "Rule in `docs/scelte_cv.md`, section 8, **to be approved** by the group" | approvata il 7 novembre 2026, **dopo** aver visto le stime (va dichiarato, come in `scelte_cv.md`) |
| 8 | Fase 3.2, Caveats | "The Phase 4 placebos across countries **will tell** whether a deviation of this size is unusual" | ora la risposta c'è: non è insolito (Croazia 11ª su 15; Spagna, Austria e Belgio hanno scarti più grandi) |
| 9 | Fase 3.2, Caveats | "a robustness check without these months **is planned in Phase 4**" | non è stato fatto (Fase 4 ridotta, 7 novembre: nessuna robustezza nuova): togliere o scrivere "not estimated" |
| 10 | Fase 3.2, Reading | "The shape is a ramp rather than a step" come conclusione | dopo i placebo la conclusione è "nessuna prova solida di un aumento persistente dovuto all'euro" (`results.tex`, `fase4_placebo.tex`): allineare |
| 11 | Fase 3.3 e 3.4 | Sottosezioni "Reading" ancora in rosso; in 3.1 manca del tutto | scriverle con la lettura dei placebo (sezione 5.1 di questo documento) |
| 12 | Fase 3.4 (OLS) | "Tests on the effects ... are in Step 3.5", ma nell'Overleaf non c'è lo step 3.5 | inserire `paper/sezioni/results/results.tex` |

### 4.2 Cose che mancano nell'Overleaf (ma sono nel repository)

- **Il risultato più forte del progetto non c'è:** l'impatto di `CP111` con FarmTreat (**2,82 punti, t = 8,44,
  p = 1/61**, più grande di tutti i 60 errori della CV). Nell'Overleaf compaiono solo le robustezze (Bai e
  Wang 1,90, OLS 2,44). È in `paper/sezioni/results/results.tex`, Tabella `tab:res-impact`.
- Step 3.5 (test all'impatto e tre numeri), 3.6 (gradino o rampa, figura `fig_persistenza.png`) e Fase 4
  (placebo e robustezze): `paper/sezioni/results/results.tex` e `paper/sezioni/fase4_placebo/`. **Scegliere una sola
  versione dei placebo** (la sottosezione breve di `results.tex` o la sezione completa di
  `fase4_placebo.tex`): oggi ci sono due testi sugli stessi numeri.
- Figure già pronte ma commentate: correlazione canonica (`output/fase2_cv/figure/bai_ng_correlazione_canonica.png`,
  con la soglia 0,71 dal 9 novembre, sezione 9) e percorso di Bai e Ng (`output/fase3_stime/figure/bai_ng_mensile_std.png`).
- La tabella delle misure croate (`docs/fase1_dati/misure_politica_croate.md`) è **vuota**: serve alla
  sezione sulle minacce all'identificazione.

### 4.3 Struttura e forma (necessario per il voto)

1. **Non c'è ancora un paper:** mancano abstract, introduzione, letteratura, sezione sulle minacce
   all'identificazione, conclusioni (con il confronto tra i metodi, che sostituisce lo step 3.7) e appendice.
   Il memorandum (Sez. 14) dice già cosa va nel testo e cosa in appendice.
2. **Titoli con i nomi** ("FASE 3.2 --- FarmTreat - GIULIA", "1b.3 - MEMY") e numerazione per fasi: vanno
   sostituiti con sezioni del paper (Data, Methods, Cross-validation, Results, Placebo, Threats, Conclusion).
3. **Note in italiano** ("Nota per noi", testo rosso, commenti "Da incollare su Overleaf"): da togliere.
4. **Bibliografia:** c'è solo nella parte 1 (4 voci). Mancano almeno Bai e Wang (2026), Bai e Ng (2021),
   Fan, Masini e Medeiros (2022), Stock e Watson (2002, citato con `\citep{stockwatson2002}` senza voce),
   Pelger e Xiong (2022, in rosso), Ahn e Luciani (2024), Luciani (2014), Newey e West (1987), Abadie,
   Diamond e Hainmueller (2010), Hobijn, Ravenna e Tambalotti (2006), Eife (2011), Eurostat (2023),
   Falagiarda et al. (2023). Un solo file `.bib` per tutto il paper, citazioni sempre con `\citet`/`\citep`.
5. **Rimandi a mano** ("Section 1.1", "Section 1.3 di Giulia", "Section 3.3"): sostituirli con `\ref`.
6. **Registro:** la parte su FarmTreat è scritta in modo divulgativo ("if French bread rose by 0.8 ..."),
   le altre in modo tecnico: uniformare (la versione tecnica è quella giusta per il paper).
7. **Doppioni:** l'algoritmo di Bai e Ng è descritto due volte (2.2 e 3.3); i placebo due volte (vedi 4.2).
   Nel paper: metodo una volta sola nella sezione Methods, CV e stime rimandano lì.
8. Refusi: "desing", "january", "MEMY".

## 5. Punti di metodo da rafforzare nel testo

### 5.1 L'effetto medio di Bai e Wang e Bai e Ng è la loro distorsione nota

L'effetto medio di Bai e Wang è la media nel post di (osservato − controfattuale pre), cioè l'errore
cumulato a 36 mesi diviso 36: è esattamente la quantità che la CV misura. Nella CV (`TOTAL`, std, 61
origini) l'errore medio a 36 mesi è +3,81 punti per Bai e Wang e +3,93 per Bai e Ng con ristima, cioè
**0,106 e 0,109 al mese**; per FarmTreat +0,24, cioè 0,007 al mese.

| Metodo | Distorsione media nella CV (al mese) | Placebo 2017 | Stima vera 2023–2025 |
|---|---|---|---|
| Bai e Wang | 0,106 | 0,099 | 0,113 |
| Bai e Ng (ristima) | 0,109 | 0,099 | 0,113 |
| FarmTreat | 0,007 | −0,005 | 0,221 |

Il modello a 2 fattori sottostima `TOTAL` di circa 0,1 punti al mese **in ogni periodo**: il suo "effetto
medio" del 2023–2025 ha la stessa grandezza. Gli intervalli HAC (p = 0,070 e 0,016) non contengono questa
distorsione, perché misurano solo il rumore attorno a un modello che si assume corretto. Frase per la
Reading di 3.1 e 3.3: *"The average effect of Bai and Wang and Bai and Ng (0.113 pp/month) is of the same
size as their average out-of-sample bias in the cross-validation (0.106–0.109 pp/month) and as their
placebo estimate in 2017 (0.099): it reflects the known downward bias of the two-factor counterfactual for
the overall index, not the euro."* Non cambia nessuna scelta: è una lettura dei numeri già prodotti.

### 5.2 L'inferenza a blocchi di FarmTreat

I 181 blocchi usano i residui **in campione** del pre, che sono un po' più piccoli degli errori fuori
campione. Il confronto con la CV mostra che qui conta poco: la semi-ampiezza della banda a 36 mesi (circa
1,8 punti) è vicina a 1,96 × RMSE della CV a 36 mesi (1,96 × 0,90 = 1,77). Il problema vero è un altro, e
vale per tutte e due le misure: entrambe assumono che il 2023–2025 assomigli al 2005–2022 (H2). Il placebo
nello spazio è l'unico controllo che usa il 2023–2025, ed è quello che mostra che scarti di 8–11 punti
sono comuni. Va scritto così nella lettura del cumulato.

### 5.3 Il rischio di cambio di regime (H2) è controllato dal placebo nello spazio, non da quello nel tempo

Il placebo di gennaio 2021 era stato previsto (memorandum, "I tre problemi seri", punto 1, e H2) proprio per
il cambio di regime europeo del 2021–2023. Con la Fase 4 ridotta è stato sostituito da gennaio 2017, che
cade in un periodo tranquillo e quindi **non** controlla quel rischio. Il controllo che resta è il placebo
nello spazio (stessi anni, paesi senza cambio di moneta). Il memorandum è stato aggiornato (v2.18); nel
paper va detto in una frase.

### 5.4 Il placebo nello spazio su `CP111`

**Aggiornamento del 9 novembre 2026: il gruppo ha deciso di usarlo** (sezione 10). Prima era "preparato, non
usato" e la decisione di farlo è arrivata dopo i risultati di `TOTAL`. Consiglio di
metterlo in appendice con la frase di trasparenza già scritta (prima in `fase4_placebo_cp111_opzionale.tex`, ora nello Step 2b di `fase4_placebo.tex`): la
regola è stata scritta prima di stimarlo, e il risultato (Croazia 1ª su 15, |impatto| / RMSE pre = 10,7
contro 8,4 del Lussemburgo) rafforza l'unico risultato significativo. Il Lussemburgo (2,1 punti a gennaio
2023 senza cambio di moneta) va citato: salti di gennaio nei ristoranti esistono anche senza euro, ma non di
questa grandezza relativa.

## 6. Pulizia del repository (fatta in questa revisione)

| Cosa | Perché |
|---|---|
| Tolto `paper/.gitkeep` | la cartella non è più vuota |
| Tolto `paper/sezioni/fase4_placebo.zip` | doppione della cartella `paper/sezioni/fase4_placebo/` (stesso contenuto, verificato file per file); per Overleaf si rifà con `zip -r` dalla cartella |
| Tolto `R/utils.R` (e la riga in `00_setup.R`) | tre funzioni mai usate da nessuno script |
| Aggiunto `output/fase1_scelte_trasformazioni/livelli/` | output di `04_confronto_livelli.R`, citato nel README della cartella ma mai committato |
| `R/config.R`: commenti su `placebo_dates`, `last_pre_anticipation`, `excluded_aggregates` | parametri superati o non usati; lasciati per non cambiare l'output di `02` |
| README principale riscritto nello stato e nella struttura | era fermo al 24 ottobre ("Fase 2 in corso", "il prossimo script è `08_`") |
| Memorandum v2.18 e scaletta aggiornati, PDF ricompilati | il PDF del memorandum era ancora alla v2.15; la "Mappa delle fasi" della scaletta segnava Fasi 3–4 "DA FARE" |

Non tolti, perché servono: i `.csv` accanto agli `.rds` (Python e lettura), `previsioni_cv.csv.gz` accanto a
`previsioni_cv.rds` (il primo si legge fuori da R), `docs/sessioni/` (storia del lavoro), gli script di
`fase1_scelte_trasformazioni/` (documentano le decisioni della Fase 1).

## 7. È un progetto da 30 e lode?

**Il lavoro empirico sì; il documento non ancora.**

Punti di forza, rari in un progetto d'esame:
- **pre-registrazione vera**, con tag git e ordine dei commit verificabile, e regole di lettura dei
  risultati scritte prima delle stime (comprese le frasi per il risultato non significativo);
- **cross-validation rolling** senza fughe di informazione, che decide k e misura la potenza (effetto minimo
  rilevabile) prima di guardare il post: la risposta all'obiezione "il machine learning non serve" è nei
  numeri (FarmTreat 0,45 e 0,23 del benchmark a 12 e 36 mesi);
- **tre metodi della letteratura recente** (Bai e Wang 2026, Bai e Ng 2021, Fan, Masini e Medeiros 2022)
  implementati da zero, con controlli incrociati esatti tra loro e con la CV;
- **placebo nel tempo e nello spazio** che vengono usati davvero: hanno cambiato la conclusione sul cumulato
  invece di decorarla;
- **riproducibilità completa** (verificata in questa revisione) e conclusioni oneste: un risultato forte e
  plausibile (ristoranti, +2,8 punti, coerente con Estonia, Lettonia e Slovenia) e un risultato nullo
  presentato con il suo effetto minimo rilevabile.

Cosa manca per la lode:
1. **il paper integrato** (sezione 4.3): oggi l'Overleaf è una raccolta di bozze per fase, con nomi nei
   titoli, note in italiano, segnaposto rossi e bibliografia quasi vuota. È la cosa che il professore legge;
2. le **correzioni della sezione 4.1** (una cifra sbagliata e frasi superate dalla Fase 4);
3. la **lettura dei metodi a 2 fattori** della sezione 5.1, che chiude in modo convincente la differenza
   tra Bai e Wang/Bai e Ng e FarmTreat;
4. **contro il "calderone"**: nel testo solo la specificazione principale; nostd, k ± 1, pannelli e
   stagionalità alternative in una tabella in appendice. Un lettore deve trovare in due pagine i tre
   risultati (impatto `TOTAL` non significativo con effetto minimo 0,7; ristoranti +2,8 significativo;
   nessuna prova robusta di un effetto persistente).

Con questi quattro punti fatti, il progetto è realisticamente da 30 e lode.

## 8. Cosa fare adesso, in ordine

1. Correggere l'Overleaf con la tabella della sezione 4.1 (circa un'ora).
2. Montare il paper unico: preambolo e bibliografia unici, sezioni del paper invece delle fasi, `results.tex`
   e una sola versione dei placebo, figure commentate rimesse.
3. Scrivere le Reading di 3.1, 3.3 e 3.4 e le conclusioni con la sezione 5.1.
4. Compilare la tabella delle misure croate e la sezione sulle minacce (Schengen, turismo, tetti ai prezzi,
   argomento della tempistica: memorandum Sez. 13).
5. Abstract e introduzione per ultimi, con il risultato dei ristoranti in evidenza (senza chiamarlo test
   principale).

## 9. Correzioni al codice (9 novembre 2026)

Correzioni ai punti della sezione 3 e alla figura della sezione 4.2. Nessuna stima cambia: rilanciati 02,
07 e 21, tutti i CSV e gli RDS di 07 e 21 sono identici a prima.

| File | Cosa è cambiato |
|---|---|
| `R/config.R` | `placebo_dates` = gennaio 2017 (il placebo fatto, `scelte_cv.md` sezione 9) invece dei due placebo superati (gennaio 2018 e 2021) |
| `R/fase4_robustezza/21_placebo_tempo.R` | la data finta si legge da `placebo_dates` invece di essere scritta a mano in quattro punti (stesso risultato) |
| `R/fase1_dati/02_verifica_dati.R` | il controllo sul placebo verifica 144 mesi pre e 36 di post finto entro dicembre 2022; i controlli passano da 30 a 29 (`verifica_dati.csv`, `docs/fase1_dati/verifica_dati.md`) |
| `R/fase2_cv/07_cv_previsioni.R` | figura della correlazione canonica con la soglia 0,71 della regola (`bai_ng_correlazione_canonica.png`); tempo di esecuzione corretto |
| README di `R/fase1_dati/`, `R/fase2_cv/`, `R/fase3_stime/`, `R/fase4_robustezza/` | frasi superate ("Qui vanno...", "Va corretto", "bozza", tempi) aggiornate |

Restano da fare solo le correzioni del testo su Overleaf (sezione 4), che non riguardano il codice.

## 10. Placebo nello spazio su `CP111`: usato (9 novembre 2026)

Decisione del gruppo: il placebo dello script 23 entra nel paper, **come controllo del risultato sui
ristoranti, non come test** (il test sull'impatto di `CP111` resta quello della CV, t = 8,44, p = 1/61).

| File | Cosa è cambiato |
|---|---|
| `docs/scelte_cv.md`, sezione 11 | stato "usato" con la dichiarazione: regola scritta prima di stimarlo; deciso di farlo dopo i risultati di `TOTAL`; deciso di usarlo dopo aver visto il suo risultato |
| `R/fase4_robustezza/23_placebo_spazio_cp111.R` | intestazione e file di controllo: "usato come controllo" invece di "preparato, non usato" (risultati identici) |
| `paper/sezioni/fase4_placebo/` | il contenuto di `fase4_placebo_cp111_opzionale.tex` diventa lo "Step 2b" dentro `fase4_placebo.tex`, dopo lo Step 2, con la frase di trasparenza; Step 4 (lettura) aggiornato sui ristoranti |
| README della Fase 4, `docs/fase4_robustezza/placebo_spazio_cp111.md`, memorandum v2.18, scaletta (nuovo step 4.2b) | stato aggiornato |

Su Overleaf (corretto il 9 novembre, perché non compilava): `fase4_placebo.tex` è autonomo (niente `\input`
interni) e cerca le figure sia nella cartella del documento principale sia in `fase4_placebo/`; se una figura
manca stampa un riquadro invece di dare errore. Basta caricare lo zip della cartella e scrivere
`\input{fase4_placebo/fase4_placebo}` nel documento principale (oppure mettere `.tex` e PNG nella radice e
scrivere `\input{fase4_placebo}`). Provato in tutti e due i modi e con `main.tex` della cartella.
