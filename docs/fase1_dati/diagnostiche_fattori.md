# Diagnostiche sui fattori (Fase 1b, step 1b.4)

Risultato di `R/fase1_dati/06_diagnostiche_fattori.R` (memorandum v2.12, Sez. 8.7). Tabelle complete
in `output/fase1_dati/diagnostiche_fattori/`, grafici in `.../figure/`.

**Dati.** Solo i controlli (UE senza HR e BG), quindi nessun problema di firewall: si usa tutto il
periodo 2005–2025 (T = 252), come nella PCA dei metodi. Pannelli: divisioni (N = 325) e gruppi
(N = 1.113), destagionalizzati con un set di medie su tutto il campione. Due versioni: standardizzata
(principale) e non standardizzata (confronto).

**Sintesi.**

1. Nella versione standardizzata c'è **un fattore forte e pervasivo** (tocca il 34–45% delle serie, in
   tutti i 25 paesi, senza un paese o una voce dominante) e alcuni fattori più deboli con un contenuto
   economico chiaro alle divisioni (2° = trasporti/energia, 3° = abbigliamento). Senza standardizzare i
   primi fattori sono concentrati su poche voci volatili.
2. Dopo i fattori resta una **correlazione a blocchi** tra voci dello stesso paese: ai gruppi è forte
   dentro la stessa divisione (0,13 contro 0,06 tra paesi diversi), alle divisioni è piccola (0,08 contro
   0,07). Conferma la scelta delle divisioni per Bai e Wang (memorandum Sez. 5.3).
3. I **caricamenti** del 2021–2025 non cambiano più di quanto cambino normalmente tra due periodi del
   pre, ma alle divisioni i due fattori si **scambiano di posto**: nel 2021–2025 il primo fattore è
   l'inflazione generale, non più l'energia.
4. **Cambio di regime**: nella versione standardizzata il rapporto tra primo e secondo autovalore sale
   nettamente dal 2022 (massimo tra fine 2022 e inizio 2023) e a fine 2025 resta sopra i livelli
   pre-2021. È il segnale descritto da Ahn e Luciani (2024): più comunanza proprio nel post. Va letto
   con cautela nella scomposizione dell'effetto di Bai e Wang tra costante e caricamenti, ed è il motivo
   del placebo di gennaio 2021.

## 1. Forza dei fattori

Per ogni fattore j: R² di ogni serie sul solo fattore j; "serie toccate" = serie con R² > 0,05; quota
del paese e della divisione ECOICOP con la somma di R² più alta. Scree plot nelle due versioni:
`figure/scree_due_versioni.png`.

**Standardizzata**

| Pannello | Fattore | Varianza spiegata | Serie toccate | Paesi | Paese principale | Divisione principale |
|---|---|---|---|---|---|---|
| Divisioni | 1 | 8,7% | 147 (45%) | 25 | PL 9% | CP01 alimentari 23% |
| | 2 | 5,0% | 42 (13%) | 24 | LU 6% | **CP07 trasporti 72%** |
| | 3 | 3,2% | 50 (15%) | 24 | DK 8% | **CP03 abbigliamento 50%** |
| | 4 | 2,8% | 55 (17%) | 21 | IE 9% | CP03 17% |
| | 5 | 2,3% | 41 (13%) | 18 | RO 11% | CP01 16% |
| Gruppi | 1 | 6,7% | 382 (34%) | 25 | PL 12% | CP05 arredamento 23% |
| | 2 | 2,9% | 201 (18%) | 25 | IE 7% | CP07 16% |
| | 3 | 2,4% | 123 (11%) | 25 | IT 7% | CP07 33% |
| | 4 | 2,2% | 136 (12%) | 24 | RO 13% | CP07 24% |
| | 5 | 2,1% | 158 (14%) | 25 | EL 8% | CP07 13% |

**Non standardizzata**

| Pannello | Fattore | Varianza spiegata | Serie toccate | Paesi | Divisione principale |
|---|---|---|---|---|---|
| Divisioni | 1 | 13,4% | 35 (11%) | 23 | **CP03 abbigliamento 56%** |
| | 2 | 7,9% | 21 (6%) | 15 | CP07 19% |
| | 3 | 7,2% | 31 (10%) | 18 | CP03 34% |
| Gruppi | 1 | 7,4% | 99 (9%) | 25 | CP07 26% |
| | 2 | 4,6% | 108 (10%) | 25 | CP03 30% |
| | 3 | 4,2% | **2 (0%)** | 1 | DE 22% (fattore locale) |

Come leggerlo:

- **Standardizzata: il 1° fattore è pervasivo.** Tocca quasi metà delle divisioni e un terzo dei gruppi,
  in tutti i paesi, e nessun paese pesa più del 12%: è un movimento comune europeo, non uno shock di un
  paese. È ciò che la teoria chiede a un fattore forte.
- **Alle divisioni i fattori 2 e 3 sono interpretabili**: trasporti (carburanti, 72%) e abbigliamento
  (saldi, 50%). Coincide con la Tabella 7 del memorandum (72% e 50%).
- **Senza standardizzare** il 1° fattore delle divisioni tocca solo l'11% delle serie ed è per metà
  abbigliamento; il 3° fattore dei gruppi tocca 2 serie di un solo paese: è un fattore *locale*, non
  pervasivo. È il motivo per cui i criteri per k danno 12–15 fattori senza standardizzare e perché
  l'R² di TOTAL crolla in quella versione (step 1b.3).

## 2. Correlazione dei residui

|corr| medio tra i residui dopo k fattori (`2_correlazione_residui.csv`).

| Pannello | Versione | k | Stesso paese | Paesi diversi | Stesso paese, stessa divisione | Stesso paese, divisione diversa |
|---|---|---|---|---|---|---|
| Divisioni | std | 2 | 0,083 | 0,067 | — | — |
| | std | 3 | 0,083 | 0,067 | — | — |
| | std | 4 | 0,081 | 0,065 | — | — |
| Gruppi | std | 2 | 0,080 | 0,062 | **0,129** | 0,076 |
| | std | 3 | 0,081 | 0,062 | **0,129** | 0,077 |
| | std | 4 | 0,079 | 0,062 | **0,126** | 0,076 |
| Divisioni | non std | 3 | 0,111 | 0,087 | — | — |
| Gruppi | non std | 3 | 0,103 | 0,074 | 0,157 | 0,098 |

Come leggerlo:

- Ai gruppi i residui di voci "sorelle" (stesso paese, stessa divisione) sono correlati il doppio di
  quelli tra paesi diversi (0,13 contro 0,06) e la differenza **non scende aggiungendo fattori** (k = 2,
  3, 4): non è un fattore mancante, è correlazione idiosincratica a blocchi (stessa fonte statistica,
  stesso mercato). Viola l'ipotesi di errori indipendenti di Bai e Wang (Assunzione A.3); alle
  divisioni la differenza quasi sparisce (0,08 contro 0,07). Riproduce la Tabella 7 del memorandum.
- Per FarmTreat questa correlazione non è un problema: è ciò che il lasso sui residui sfrutta.
- Senza standardizzare la correlazione residua è più alta ovunque.

## 3. Stabilità dei caricamenti (ipotesi H2)

PCA separate sui due periodi, correlazione generalizzata di Pelger e Xiong (2022) tra i caricamenti:
va da 0 a k; k = stesso spazio. Riferimento: due periodi del pre, 2005–2012 contro 2013–2020, per
sapere quanto cambiano "di solito" (`3_stabilita_caricamenti.csv`).

| Pannello | Versione | k | 2005–2020 vs 2021–2025 | Riferimento 2005–2012 vs 2013–2020 |
|---|---|---|---|---|
| Divisioni | std | 1 | 0,14 | 0,56 |
| | std | **2** | **0,95** | 0,79 |
| | std | 3 | 1,00 | 1,03 |
| Gruppi | std | 3 | 0,36 | 0,42 |
| | std | 5 | 1,02 | 0,92 |
| Divisioni | non std | 2 | 0,41 | 0,99 |
| Gruppi | non std | 3 | 0,61 | 0,54 |

Come leggerlo:

- I valori sono lontani da k anche nel riferimento: con 60–96 mesi per periodo i caricamenti dei
  fattori deboli sono stimati con molto rumore. Per questo il confronto giusto è con il riferimento,
  non con k.
- **Divisioni, k = 2 (Bai e Wang): il 2021–2025 non è meno stabile del normale** (0,95 contro 0,79).
- **Con k = 1 il valore crolla (0,14)**: i due fattori si scambiano di posto. Nel 2005–2020 il 1°
  fattore è trasporti/energia (63%) e il 2° alimentari e servizi; nel 2021–2025 il 1° è l'inflazione
  generale (alimentari, arredamento) e il 2° i trasporti (55%). Il 1° fattore del pre e il 2° del post
  hanno correlazione 0,71. Lo spazio a due fattori resta, cambia l'importanza relativa.
- Ai gruppi la stabilità post è come quella del riferimento (0,36 contro 0,42 con k = 3).
- Senza standardizzare, alle divisioni lo spazio a due fattori cambia molto di più del normale (0,41
  contro 0,99).

## 4. Cambio di regime (Ahn e Luciani, 2024)

Rapporto tra 1° e 2° autovalore della matrice di correlazione (std) o di covarianza (non std) dei
controlli su finestre mobili di 5 e 10 anni, mese per mese; asse = fine della finestra
(`4_regime_finestre_mobili.csv`, grafico `figure/regime_rapporto_autovalori.png`). Le finestre di 10
anni partono a dicembre 2014, la prima con 10 anni di dati.

| Pannello | Versione | Finestra | Media fino al 2020 | Media dal 2021 | Massimo (mese) | Dic 2025 |
|---|---|---|---|---|---|---|
| Divisioni | std | 5 anni | 1,39 | **2,02** | 2,80 (nov 2022) | 1,88 |
| | std | 10 anni | 1,65 | **2,31** | 2,81 (nov 2022) | 2,16 |
| Gruppi | std | 5 anni | 1,29 | **1,89** | 2,53 (feb 2023) | 1,63 |
| | std | 10 anni | 1,39 | **2,74** | 3,60 (mar 2023) | 2,62 |
| Divisioni | non std | 5 anni | 1,79 | 1,43 | 3,84 (dic 2009) | 2,02 |
| Gruppi | non std | 5 anni | 1,45 | 1,18 | 2,26 (feb 2015) | 1,30 |

Come leggerlo:

- **Versione standardizzata: il rapporto sale nettamente dal 2022**, con il massimo tra novembre 2022 e
  marzo 2023, cioè nell'ondata di inflazione: un solo fattore domina più del solito, molte voci si
  muovono insieme. A fine 2025 scende ma resta sopra i livelli pre-2021. È il "regime di maggiore
  comunanza" di Ahn e Luciani (2024).
- **Cosa implica per il progetto** (memorandum Sez. 8.7 e 12): l'ipotesi H2 (caricamenti dei controlli
  stabili) è a rischio proprio nel post. Non invalida i metodi (lo spazio dei fattori alle divisioni è
  stabile, punto 3), ma la **scomposizione dell'effetto di Bai e Wang tra costante e caricamenti va
  letta con cautela**: un cambio dei caricamenti croati dal 2022 può riflettere il nuovo regime europeo e
  non l'euro. Lo controllano il placebo di gennaio 2021 e la versione con il solo cambio di costante.
- Nella versione non standardizzata il rapporto non sale: lì i primi autovalori riflettono le voci più
  volatili, non la comunanza.
