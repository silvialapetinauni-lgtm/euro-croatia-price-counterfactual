# `croazia/` — serie trattate

Le due serie croate: HR_TOTAL (indice generale) e HR_CP111 (ristoranti e bar). Mai standardizzate.

| File | Contenuto | Step |
|---|---|---|
| `hr_inflazione_grezza` | variazioni mensili non destagionalizzate (largo: `time`, `HR_TOTAL`, `HR_CP111`) | **Fase 2 (CV)**: in ogni finestra si ricalcolano le medie a due blocchi sul solo pre della finestra |
| `hr_destag_2blocchi` | variazioni meno le medie stagionali a due blocchi (2005–2012, 2013–2022; post con il blocco 2; per CP111 gennaio 2017 escluso dalla media) | **Fase 3 (stime)**: variabile dipendente di Bai e Wang, FarmTreat e benchmark |
| `hr_medie_stagionali_2blocchi` | formato lungo (`serie`, `blocco`, `mese`, `media`): le 24 medie per serie | **Fase 3**: si risommano al controfattuale per tornare alle variazioni e ai livelli dei prezzi (effetti cumulati) |
