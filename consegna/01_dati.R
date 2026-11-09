# =========================================================================
# 01_dati.R
# Fase 1 - Dati: download, trasformazioni, verifica, diagnostiche sui fattori
#
# Ogni passo e' una funzione (passo_XX_...) con, sopra, la descrizione di cosa
# fa, dei suoi input e dei suoi output. In fondo al file i passi vengono
# eseguiti in ordine. Da lanciare dalla cartella principale della consegna,
# dopo i file delle fasi precedenti:  Rscript 01_dati.R
# I percorsi citati nelle descrizioni (R/fase.../NN_nome.R) sono i nomi
# originali dei passi, ora funzioni di questo file.
# =========================================================================

source("00_setup.R")

# =====================================================================
# 01_download_hicp.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Cosa fa:
#   1. scarica gli indici HICP mensili (Eurostat, ECOICOP v2, base 2025=100)
#      per i paesi UE + Norvegia, Islanda, Svizzera
#   2. scarica i pesi delle voci (per mille, annuali)
#   3. conta quante serie complete ci sono per livello COICOP
#      -> sono i numeri N (controlli), n0 (voci croate) e T0 del memorandum
#
# Output (cartella data/raw/):
#   hicp_minr_I25.rds   indici mensili grezzi
#   hicp_iw.rds         pesi delle voci
#   conteggi.csv        N, n0, T0 per livello COICOP
#
# Prima volta: install.packages(c("hicp", "data.table"))
# Da lanciare dalla cartella principale del repository.
# =====================================================================
passo_01_download_hicp <- function() {
  library(hicp)
  library(data.table)

  options(hicp.coicop.version = "ecoicop2.hicp",  # classificazione in uso da febbraio 2026
          hicp.coicop.prefix  = "CP",
          hicp.all.items.code = "TOTAL")

  dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

  # --- Paesi -----------------------------------------------------------
  # UE27 (attenzione: la Grecia in Eurostat è "EL", non "GR")
  ue27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
             "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
  extra <- c("NO","IS","CH")              # solo per la robustezza
  paesi <- c(ue27, extra)

  # Donor pool principale: UE senza Croazia (trattata) e Bulgaria (euro dal 2026)
  donor <- setdiff(ue27, c("HR", "BG"))

  # Scarica un paese alla volta: richieste più piccole, e se una fallisce si vede quale.
  scarica_per_paese <- function(id, filters, date.range) {
    lista <- lapply(paesi, function(g) {
      message("Scarico ", id, " per ", g, " ...")
      d <- tryCatch(
        hicp::data(id = id, filters = c(filters, list(geo = g)), date.range = date.range),
        error = function(e) { message("  errore: ", conditionMessage(e)); NULL }
      )
      Sys.sleep(1)  # pausa per non sovraccaricare l'API di Eurostat
      d
    })
    vuoti <- paesi[vapply(lista, function(d) is.null(d) || nrow(d) == 0, logical(1))]
    list(dati = rbindlist(lista, fill = TRUE), vuoti = vuoti)
  }

  # --- 1. Indici mensili -----------------------------------------------
  # Se il file esiste già (download fatto in precedenza) lo ricarica e basta.
  # Per forzare un nuovo download, cancellare data/raw/hicp_minr_I25.rds.
  file_indici <- "data/raw/hicp_minr_I25.rds"

  if (file.exists(file_indici)) {
    hicp_raw <- readRDS(file_indici)
    message("Indici già scaricati: caricati dal file (", nrow(hicp_raw), " righe)")
  } else {
    res <- scarica_per_paese("prc_hicp_minr", list(unit = "I25"), c("1996-01", "2025-12"))
    # Non salvare un file incompleto: verrebbe poi ricaricato senza accorgersene.
    if (length(res$vuoti) > 0)
      stop("Nessun indice per: ", paste(res$vuoti, collapse = ", "),
           ". Rilanciare lo script (il file non è stato salvato).")
    hicp_raw <- res$dati
    saveRDS(hicp_raw, file_indici)
    message("Indici salvati: ", nrow(hicp_raw), " righe")
  }

  # --- 2. Pesi delle voci ----------------------------------------------
  # La richiesta con tutti i paesi insieme restituiva 404: un paese alla volta,
  # dal 2005 (inizio del nostro campione).
  file_pesi <- "data/raw/hicp_iw.rds"

  if (file.exists(file_pesi)) {
    pesi_raw <- readRDS(file_pesi)
    message("Pesi già scaricati: caricati dal file (", nrow(pesi_raw), " righe)")
  } else {
    res <- scarica_per_paese("prc_hicp_iw", list(), c("2005", "2025"))
    if (length(res$vuoti) > 0)
      message("ATTENZIONE: nessun peso per ", paste(res$vuoti, collapse = ", "),
              " (datafilters(id = \"prc_hicp_iw\") mostra i filtri ammessi)")
    pesi_raw <- res$dati
    saveRDS(pesi_raw, file_pesi)
    message("Pesi salvati: ", nrow(pesi_raw), " righe")
  }

  # --- 3. Conteggi per scegliere il livello COICOP ---------------------
  h <- copy(hicp_raw)
  h[, values := as.numeric(values)]
  if (!inherits(h$time, "Date")) h[, time := as.Date(paste0(time, "-01"))]  # "2005-01" -> data

  # Solo l'indice generale e le voci COICOP; fuori gli aggregati speciali (FOOD, NRG, ...)
  h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]+$", coicop18)]
  h[, livello := fcase(coicop18 == "TOTAL",  "0_totale",
                       nchar(coicop18) == 4, "1_divisione",     # CP01
                       nchar(coicop18) == 5, "2_gruppo",        # CP011
                       nchar(coicop18) == 6, "3_classe",        # CP0111
                       nchar(coicop18) == 7, "4_sottoclasse",   # CP01111
                       nchar(coicop18) == 8, "5_sottoclasse_nazionale")]  # CP011131

  # Una riga per paese-voce-mese: duplicati vorrebbero dire un filtro sbagliato
  dup <- h[, .N, by = .(geo, coicop18, time)][N > 1]
  if (nrow(dup) > 0) stop("Righe duplicate per paese-voce-mese: controllare i filtri")

  # Da quando esistono le serie croate? Se dopo il 2005, spostare 'inizio'.
  prima_hr <- h[geo == "HR" & !is.na(values),
                .(prima_osservazione = min(time), ultima = max(time), voci = uniqueN(coicop18)),
                by = livello]
  setorder(prima_hr, livello)
  print(prima_hr)

  inizio    <- as.Date("2005-01-01")
  fine_pre  <- as.Date("2022-12-01")  # ultimo mese prima dell'euro
  fine_post <- as.Date("2025-12-01")  # Bulgaria nell'euro dal 2026
  mesi      <- seq(inizio, fine_post, by = "month")
  T0        <- length(seq(inizio, fine_pre, by = "month"))

  # Una serie è "completa" se non ha mesi mancanti tra inizio e fine_post
  completezza <- h[time >= inizio & time <= fine_post,
                   .(n_ok = sum(!is.na(values))), by = .(geo, coicop18, livello)]
  completezza[, completa := n_ok == length(mesi)]
  completezza[, quasi    := n_ok >= length(mesi) - 6]  # al massimo 6 mesi mancanti

  conteggi <- completezza[, .(
      N_controlli           = sum(completa & geo %in% donor),
      N_controlli_con_extra = sum(completa & geo %in% c(donor, extra)),  # + NO, IS, CH
      n0_voci_croate        = sum(completa & geo == "HR"),
      N_controlli_quasi     = sum(quasi & geo %in% donor)),
    by = livello]
  conteggi[, T0 := T0]
  conteggi[, N_su_T0 := round(N_controlli / T0, 1)]
  setorder(conteggi, livello)
  print(conteggi)
  fwrite(conteggi, "data/raw/conteggi.csv")

  # Paesi con poche serie complete al livello dei gruppi (possibili problemi di copertura)
  print(completezza[livello == "2_gruppo", .(gruppi_completi = sum(completa), gruppi = .N),
                    by = geo][order(gruppi_completi)])

  # Copertura dei pesi: anni disponibili per paese
  if (nrow(pesi_raw) > 0)
    print(pesi_raw[, .(primo_anno = min(time), ultimo_anno = max(time), voci = uniqueN(coicop18)),
                   by = geo][order(primo_anno)])
}

# =====================================================================
# 03_trasforma_dati.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Trasformazione dei dati secondo il MEMORANDUM v2.11 (sezioni
# "Trasformazioni e stagionalita'" e "Standardizzazione"). Solo dati:
# niente PCA, diagnostiche, CV o stime.
#
#   1. variazioni mensili 100 * Delta log P (gen 2005 - dic 2025, 252 mesi)
#   2. HR_TOTAL e HR_CP111: medie stagionali a due blocchi (2005-2012,
#      2013-2022) stimate solo sul pre; il post usa il blocco 2; per CP111
#      gennaio 2017 (IVA ristorazione) e' escluso dalla media dei gennaio
#   3. controlli (gruppi, divisioni) e benchmark: un solo set di 12 medie
#      su tutto il campione 2005-2025
#   4. standardizzazione solo dei controlli (versioni std e nostd)
#
# Input:  data/raw/hicp_minr_I25.rds
# Output: data/processed/*.rds e *.csv (formato largo, una riga per mese),
#         nelle sottocartelle croazia/, controlli_gruppi/, controlli_divisioni/,
#         benchmark/, supporto/
# Non tocca data/processed/dati_preparati.rds (versione v2.8).
# Prima volta: install.packages("data.table")
# Da eseguire dalla cartella principale del progetto.
# =====================================================================
passo_03_trasforma_dati <- function() {
  library(data.table)

  out_dir <- "data/processed"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  # --- Parametri (come 01_download_hicp.R e 05_cv_...) -------------------
  ue27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
             "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
  donor <- setdiff(ue27, c("HR", "BG"))          # 25 paesi di controllo
  id_hr <- c("HR_TOTAL", "HR_CP111")
  dic04     <- as.Date("2004-12-01")             # primo livello
  fine_pre  <- as.Date("2022-12-01")
  fine_post <- as.Date("2025-12-01")
  attesi    <- c(gruppi = 1113, divisioni = 325, benchmark_TOTAL = 25, benchmark_CP111 = 25)

  # --- Lettura e completezza --------------------------------------------
  h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
  h[, values := as.numeric(values)]
  h[, time := as.Date(paste0(time, "-01"))]
  h <- h[geo %in% c(donor, "HR") & time >= dic04 & time <= fine_post]
  h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]{2,3}$", coicop18)]
  h[, id := paste(geo, coicop18, sep = "_")]
  mesi_liv <- seq(dic04, fine_post, by = "month")

  # Completezza per coppia paese x voce: tutti i 253 livelli presenti e positivi
  comp <- h[, .(n_ok  = sum(!is.na(values)),
                n_neg = sum(!is.na(values) & values <= 0)),
            by = .(id, geo, coicop18)]
  comp[, completa := n_ok == length(mesi_liv) & n_neg == 0]
  comp[, motivo := fifelse(n_ok < length(mesi_liv),
                           paste0(length(mesi_liv) - n_ok, " mesi mancanti su ", length(mesi_liv)),
                           fifelse(n_neg > 0, paste0(n_neg, " valori non positivi"), ""))]

  # Pannelli: un livello ECOICOP alla volta, solo paesi di controllo
  pannelli_def <- list(
    gruppi          = comp[geo %in% donor & grepl("^CP[0-9]{3}$", coicop18)],
    divisioni       = comp[geo %in% donor & grepl("^CP[0-9]{2}$", coicop18)],
    benchmark_TOTAL = comp[geo %in% donor & coicop18 == "TOTAL"],
    benchmark_CP111 = comp[geo %in% donor & coicop18 == "CP111"])
  pannelli <- lapply(pannelli_def, function(d) sort(d[completa == TRUE, id]))

  if (!all(comp[id %in% id_hr, completa]) || sum(comp$id %in% id_hr) != 2)
    stop("Le serie croate HR_TOTAL / HR_CP111 non sono complete")

  for (p in names(attesi)) if (length(pannelli[[p]]) != attesi[[p]])
    message("AVVISO: pannello ", p, ": trovate ", length(pannelli[[p]]),
            " serie complete, attese ", attesi[[p]])

  # --- 1. Variazioni mensili --------------------------------------------
  tutte <- unique(c(id_hr, unlist(pannelli)))
  w <- dcast(h[id %in% tutte], time ~ id, value.var = "values")
  setorder(w, time)
  stopifnot(identical(w$time, mesi_liv))
  L <- as.matrix(w[, ..tutte])
  infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
  date <- w$time[-1]
  TT   <- nrow(infl)
  mese <- as.integer(format(date, "%m"))
  anno <- as.integer(format(date, "%Y"))
  pre  <- date <= fine_pre
  blocco <- ifelse(anno <= 2012, 1L, 2L)        # blocco croato (post -> 2)
  iva_t  <- date == as.Date("2017-01-01")

  # --- 2. Croazia: medie stagionali a due blocchi, solo pre -------------
  # Restituisce le 24 medie (serie, blocco, mese); 'y' e' la serie grezza
  medie_hr <- function(y, s) {
    escl <- if (s == "HR_CP111") iva_t else rep(FALSE, TT)
    rbindlist(lapply(1:2, function(b) data.table(
      serie = s, blocco = b, mese = 1:12,
      media = sapply(1:12, function(m) mean(y[pre & blocco == b & mese == m & !escl])))))
  }
  medie_stag_hr <- rbindlist(lapply(id_hr, function(s) medie_hr(infl[, s], s)))

  # Ogni mese toglie la media del suo mese di calendario e del suo blocco
  hr_grezza <- infl[, id_hr]
  hr_destag <- hr_grezza
  for (s in id_hr) {
    mu <- medie_stag_hr[serie == s]
    hr_destag[, s] <- hr_grezza[, s] - mu$media[match(paste(blocco, mese), paste(mu$blocco, mu$mese))]
  }

  # --- 3. Controlli e benchmark: 12 medie su tutto il campione ----------
  destag_pieno <- function(X) {
    for (m in 1:12) {
      sel <- mese == m
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    X
  }
  grezze <- lapply(pannelli, function(ids) infl[, ids, drop = FALSE])
  destag <- lapply(grezze, destag_pieno)

  # --- 4. Standardizzazione: solo i controlli ---------------------------
  std <- list(); sd_tab <- list()
  for (p in c("gruppi", "divisioni")) {
    X  <- destag[[p]]
    mu <- colMeans(X)
    sg <- apply(X, 2, sd)
    std[[p]] <- sweep(sweep(X, 2, mu), 2, sg, "/")
    sd_tab[[p]] <- data.table(pannello = p, serie = colnames(X), media = mu, sd = sg)
  }
  sd_tab <- rbindlist(sd_tab)

  # --- Salvataggio --------------------------------------------------------
  largo <- function(X) data.table(time = date, X)
  # Ogni file va nella sottocartella del suo gruppo (vedi data/processed/README.md)
  cartella <- function(nome) fcase(startsWith(nome, "hr_"),                  "croazia",
                                   startsWith(nome, "controlli_gruppi"),     "controlli_gruppi",
                                   startsWith(nome, "controlli_divisioni"),  "controlli_divisioni",
                                   startsWith(nome, "benchmark_"),           "benchmark",
                                   default = "supporto")
  salva <- function(d, nome) {
    dir_f <- file.path(out_dir, cartella(nome))
    dir.create(dir_f, showWarnings = FALSE)
    saveRDS(d, file.path(dir_f, paste0(nome, ".rds")))
    fwrite(d, file.path(dir_f, paste0(nome, ".csv")))
  }

  calendario <- data.table(time = date, anno = anno, mese = mese,
                           post = date > fine_pre, blocco_hr = blocco,
                           impulso_CP111_2017 = as.integer(iva_t))

  elenco <- rbindlist(lapply(names(pannelli), function(p)
    data.table(pannello = p, serie = pannelli[[p]])))
  scartate <- rbindlist(lapply(names(pannelli_def), function(p)
    pannelli_def[[p]][completa == FALSE, .(pannello = p, serie = id, motivo)]))
  setorder(scartate, pannello, serie)

  file_out <- list(
    hr_inflazione_grezza               = largo(hr_grezza),
    hr_destag_2blocchi                 = largo(hr_destag),
    hr_medie_stagionali_2blocchi       = medie_stag_hr,
    controlli_gruppi_destag_nostd      = largo(destag$gruppi),
    controlli_gruppi_destag_std        = largo(std$gruppi),
    controlli_divisioni_destag_nostd   = largo(destag$divisioni),
    controlli_divisioni_destag_std     = largo(std$divisioni),
    controlli_gruppi_inflazione_grezza    = largo(grezze$gruppi),
    controlli_divisioni_inflazione_grezza = largo(grezze$divisioni),
    benchmark_TOTAL_destag             = largo(destag$benchmark_TOTAL),
    # TOTAL dei 25 paesi non destagionalizzato: per i placebo tra paesi (memorandum Sez. 5)
    benchmark_TOTAL_inflazione_grezza  = largo(grezze$benchmark_TOTAL),
    benchmark_CP111_destag             = largo(destag$benchmark_CP111),
    calendario                         = calendario,
    deviazioni_standard_controlli      = sd_tab,
    elenco_serie                       = elenco,
    elenco_serie_scartate              = scartate)
  for (n in names(file_out)) salva(file_out[[n]], n)

  # I README di data/processed/ e delle sottocartelle sono scritti a mano:
  # se cambia un file, aggiornarli.
  n_p <- sapply(pannelli, length)
  cat("Eseguito il", format(Sys.Date(), "%d/%m/%Y"), "\n",
      file = file.path(out_dir, "supporto", "data_esecuzione.txt"))

  # --- Controlli finali ---------------------------------------------------
  esito <- function(nome, ok) cat(sprintf("[%s] %s\n", if (isTRUE(ok)) "OK" else "NO", nome))
  cat("\n===== CONTROLLI =====\n")

  # 1. Righe e NA
  larghi <- names(file_out)[sapply(file_out, function(d) "time" %in% names(d))]
  righe_ok <- all(sapply(file_out[larghi], function(d)
    nrow(d) == 252 && sum(d$time <= fine_pre) == 216 && sum(d$time > fine_pre) == 36))
  esito(sprintf("1a. 252 mesi (216 pre, 36 post) in %d file larghi", length(larghi)), righe_ok)
  esito("1b. nessun NA in nessun file", !any(sapply(file_out, anyNA)))

  # 2. Conteggi
  for (p in names(attesi))
    esito(sprintf("2. %s: %d serie (attese %d)", p, n_p[[p]], attesi[[p]]), n_p[[p]] == attesi[[p]])
  cat("   serie scartate per pannello:\n"); print(scartate[, .N, by = pannello])

  # 3. Firewall: post sostituito con numeri a caso -> medie identiche
  set.seed(1)
  fw <- rbindlist(lapply(id_hr, function(s) {
    y <- infl[, s]; y[!pre] <- rnorm(sum(!pre), sd = 10); medie_hr(y, s) }))
  esito(sprintf("3. firewall: medie croate invariate con il post casuale (max diff = %g)",
                max(abs(fw$media - medie_stag_hr$media))), identical(fw$media, medie_stag_hr$media))

  # 4. Gennaio 2017 escluso dalla media CP111
  y111 <- infl[, "HR_CP111"]
  con  <- mean(y111[pre & blocco == 2 & mese == 1])
  senza <- medie_stag_hr[serie == "HR_CP111" & blocco == 2 & mese == 1, media]
  cat(sprintf("   HR_CP111, gennaio blocco 2: senza 2017 = %.4f, con 2017 = %.4f\n", senza, con))
  esito("4. gennaio 2017 escluso (medie diverse)", !isTRUE(all.equal(senza, con)))
  esito("4b. gennaio 2017 resta nella serie destagionalizzata",
        !is.na(hr_destag[iva_t, "HR_CP111"]) && hr_destag[iva_t, "HR_CP111"] != hr_grezza[iva_t, "HR_CP111"])

  # 5. Medie e sd
  for (p in c("gruppi", "divisioni")) {
    esito(sprintf("5. %s std: media ~0 (max |m| = %.1e), sd ~1 (max |sd-1| = %.1e)", p,
                  max(abs(colMeans(std[[p]]))), max(abs(apply(std[[p]], 2, sd) - 1))),
          max(abs(colMeans(std[[p]]))) < 1e-10 && max(abs(apply(std[[p]], 2, sd) - 1)) < 1e-10)
    esito(sprintf("5. %s nostd: media ~0 (max |m| = %.1e)", p, max(abs(colMeans(destag[[p]])))),
          max(abs(colMeans(destag[[p]]))) < 1e-10)
  }

  # 6. Stesse colonne nello stesso ordine
  for (p in c("gruppi", "divisioni"))
    esito(sprintf("6. %s: colonne std = nostd = grezza, stesso ordine", p),
          identical(names(file_out[[paste0("controlli_", p, "_destag_std")]]),
                    names(file_out[[paste0("controlli_", p, "_destag_nostd")]])) &&
          identical(names(file_out[[paste0("controlli_", p, "_destag_std")]]),
                    names(file_out[[paste0("controlli_", p, "_inflazione_grezza")]])))

  # 6b. Benchmark TOTAL grezzo: stesse colonne del destag, e destagionalizzato lo riproduce
  esito("6b. benchmark_TOTAL_inflazione_grezza: stesse colonne di benchmark_TOTAL_destag e destag(grezza) = destag",
        identical(names(file_out$benchmark_TOTAL_inflazione_grezza), names(file_out$benchmark_TOTAL_destag)) &&
        isTRUE(all.equal(destag_pieno(grezze$benchmark_TOTAL), destag$benchmark_TOTAL)))

  # 7. Medie stagionali croate
  cat("\n7. Medie stagionali croate (punti percentuali):\n")
  print(dcast(medie_stag_hr, mese ~ serie + blocco, value.var = "media"), digits = 3)
  gen <- medie_stag_hr[serie == "HR_TOTAL" & mese == 1, media]
  esito(sprintf("7. HR_TOTAL gennaio: blocco 1 = %.3f, blocco 2 = %.3f (atteso + / -)", gen[1], gen[2]),
        gen[1] > 0 && gen[2] < 0)
}

# =====================================================================
# 02_verifica_dati.R
# Verifica che i dati scaricati con 01_download_hicp.R siano adatti
# all'analisi del memorandum (campioni, donor pool, CV, placebo, pesi,
# struttura fattoriale, rumore delle serie croate). Non modifica i dati.
#
# La parte "Rumore delle serie croate" (memorandum v2.12, Sez. 6) usa i file
# di data/processed/: lanciare prima R/fase1_dati/03_trasforma_dati.R.
#
# Output: output/fase1_dati/verifica_dati.csv (un controllo per riga, OK/NO)
#         output/fase1_dati/rumore_serie_croate.csv (varianza spiegata e R2 pre)
#         output/fase1_dati/numero_fattori.csv (IC_p2 e rapporto tra autovalori, campione intero e pre)
#         output/fase1_dati/stagionalita_hr_break.csv (test F sui due blocchi)
#         output/fase1_dati/figure/medie_stagionali_hr.png, scree_controlli.png
# Da lanciare dalla cartella principale del repository.
# =====================================================================
passo_02_verifica_dati <- function() {
  library(data.table)

  h <- readRDS(file.path(path_raw, "hicp_minr_I25.rds"))
  w <- readRDS(file.path(path_raw, "hicp_iw.rds"))

  # Solo indice generale e voci COICOP; livello = numero di cifre
  h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]+$", coicop18)]
  h[, livello := fifelse(coicop18 == "TOTAL", 1L, nchar(coicop18) - 2L)]  # 2 div, 3 gruppi, 4 classi
  h[, time := as.Date(paste0(time, "-01"))]

  mesi <- seq(sample_start, sample_end, by = "month")
  T0   <- length(seq(sample_start, last_pre, by = "month"))
  T1   <- length(mesi) - T0

  finestra <- h[time >= sample_start & time <= sample_end]
  complete <- finestra[, .(n_ok = sum(!is.na(values) & values > 0)), by = .(geo, coicop18, livello)
                       ][n_ok == length(mesi)]

  gruppi_hr    <- complete[geo == treated_country & livello == 3, coicop18]
  gruppi_donor <- complete[geo %in% donor_countries & livello == 3]
  N_gruppi     <- nrow(gruppi_donor)

  risultati <- list()
  controlla <- function(nome, valore, ok) {
    risultati[[length(risultati) + 1]] <<- data.table(controllo = nome, valore = as.character(valore),
                                                      esito = ifelse(ok, "OK", "NO"))
  }

  # --- Campioni ----------------------------------------------------------
  controlla("T0 (mesi pre: 2005-01 - 2022-12)", T0, T0 == 216)
  controlla("T1 (mesi post: 2023-01 - 2025-12)", T1, T1 == 36)
  controlla("HICP totale croato completo", treated_country %in% complete[coicop18 == "TOTAL", geo],
            treated_country %in% complete[coicop18 == "TOTAL", geo])
  controlla("Inizio serie croate (gruppi)",
            format(h[geo == treated_country & livello == 3 & !is.na(values), min(time)]),
            h[geo == treated_country & livello == 3 & !is.na(values), min(time)] <= sample_start)

  # --- Alta dimensione ---------------------------------------------------
  controlla("n0: gruppi croati completi", length(gruppi_hr), length(gruppi_hr) >= 40)
  controlla("N: gruppi di controllo completi (UE25)", N_gruppi, N_gruppi > T0)
  controlla("N/T0 al livello gruppi", round(N_gruppi / T0, 1), N_gruppi / T0 > 1)
  controlla("N/finestra iniziale CV (120 mesi)", round(N_gruppi / cv_initial_window, 1),
            N_gruppi > cv_initial_window)
  N_classi <- complete[geo %in% donor_countries & livello == 4, .N]
  controlla("N: classi di controllo complete (robustezza)", N_classi, N_classi > T0)

  # --- Donor pool --------------------------------------------------------
  per_paese <- gruppi_donor[, .N, by = geo]
  controlla("Paesi del donor pool con gruppi completi", nrow(per_paese),
            nrow(per_paese) == length(donor_countries))
  controlla("Minimo gruppi completi per paese donor", min(per_paese$N), min(per_paese$N) >= 30)
  controlla("Bulgaria e Croazia escluse dai controlli",
            !any(c("BG", "HR") %in% donor_countries), !any(c("BG", "HR") %in% donor_countries))
  extra_ok <- complete[geo %in% donor_countries_extra & livello == 3, .N, by = geo]
  controlla("Gruppi completi NO / IS / CH (robustezza)",
            paste(donor_countries_extra, "=", sapply(donor_countries_extra, function(g)
              sum(extra_ok[geo == g, N])), collapse = ", "), TRUE)

  # Benchmark a bassa dimensione: stessa voce negli altri paesi
  stessa_voce <- gruppi_donor[coicop18 %in% gruppi_hr, .N, by = coicop18]
  controlla("Benchmark: min paesi per stessa voce croata",
            paste0(min(stessa_voce$N), " (", stessa_voce[which.min(N), coicop18], ")"),
            min(stessa_voce$N) >= 10)
  controlla("Benchmark: max paesi (p del disegno A)", max(stessa_voce$N), max(stessa_voce$N) < T0)

  # --- Voci per l'eterogeneità --------------------------------------------
  voci_chiave <- c(CP111 = "ristoranti e bar", CP045 = "energia", CP011 = "alimentari",
                   CP131 = "cura della persona (parrucchieri)")
  for (v in names(voci_chiave))
    controlla(paste0("Voce croata completa: ", v, " (", voci_chiave[v], ")"),
              v %in% gruppi_hr, v %in% gruppi_hr)

  # --- Cross-validation e placebo -----------------------------------------
  origini <- T0 - cv_initial_window - cv_horizon + 1
  controlla("Origini della CV rolling", origini, origini == 61)
  for (d in as.list(placebo_dates)) {
    pre  <- length(seq(sample_start, d, by = "month")) - 1
    post <- length(seq(d, last_pre, by = "month"))
    controlla(paste("Placebo", format(d, "%Y-%m"), ": mesi pre / post entro 2022"),
              paste(pre, "/", post), pre >= 60 && post >= 24)
  }

  # --- Pesi --------------------------------------------------------------
  w_hr <- w[geo == treated_country & coicop18 %in% gruppi_hr & time %in% c("2023", "2024", "2025")]
  controlla("Pesi croati 2023-25 per tutti i gruppi usati",
            paste(uniqueN(w_hr[values > 0, coicop18]), "su", length(gruppi_hr)),
            uniqueN(w_hr[values > 0, coicop18]) == length(gruppi_hr))
  quota <- w[geo == treated_country & coicop18 %in% gruppi_hr & time == "2023", sum(values)] / 10
  controlla("Quota della spesa croata coperta dai gruppi usati (2023, %)", round(quota, 1), quota > 95)

  # --- Struttura fattoriale (pre-trattamento, controlli) -------------------
  pan <- finestra[geo %in% donor_countries & livello == 3 & time <= last_pre]
  pan <- pan[paste(geo, coicop18) %in% gruppi_donor[, paste(geo, coicop18)]]
  setorder(pan, geo, coicop18, time)
  pan[, dl := c(NA, diff(log(values))) * 100, by = .(geo, coicop18)]
  pan <- pan[time > sample_start]                                   # perde il primo mese
  pan[, dl := dl - mean(dl), by = .(geo, coicop18, mese = month(time))]  # medie stagionali (solo pre)
  pan[, dl := (dl - mean(dl)) / sd(dl), by = .(geo, coicop18)]
  X <- as.matrix(dcast(pan, time ~ geo + coicop18, value.var = "dl")[, -1])
  ev <- eigen(crossprod(t(X)) / (nrow(X) * ncol(X)), symmetric = TRUE, only.values = TRUE)$values
  quota_fatt <- cumsum(ev) / sum(ev)

  # Criterio IC_p2 di Bai e Ng (2002)
  Tn <- nrow(X); Nn <- ncol(X)
  ic <- sapply(1:bai_ng_kmax, function(k)
    log(sum(ev[-(1:k)])) + k * (Nn + Tn) / (Nn * Tn) * log(min(Nn, Tn)))
  controlla("Pannello per la PCA (T0-1 mesi x N serie)", paste(Tn, "x", Nn), Nn > Tn)
  controlla("Varianza spiegata da 1 / 3 / 5 / 10 fattori (%)",
            paste(round(100 * quota_fatt[c(1, 3, 5, 10)], 1), collapse = " / "), TRUE)
  controlla("Numero di fattori Bai-Ng IC_p2 (kmax = 15)", which.min(ic), which.min(ic) < bai_ng_kmax)

  # --- Rumore delle serie croate (memorandum Sez. 6) ----------------------
  # Quanto i fattori dei controlli spiegano TOTAL e CP111 croati prima dell'euro.
  # Solo pre (gen 2005 - dic 2022). Controlli: medie stagionali e standardizzazione
  # ricalcolate sul solo pre dai file grezzi. Serie croate: destagionalizzate a
  # due blocchi (medie gia' calcolate sul solo pre). Pannelli e k come i metodi:
  # divisioni k = 2 (Bai e Wang, Bai e Ng), gruppi k = 14 (PCR/FarmTreat), gruppi
  # k = 3 (Bai e Ng IC_p2, confronto con la Tabella 14 del memorandum).
  pp <- file.path(path_processed)
  if (!file.exists(file.path(pp, "croazia", "hr_destag_2blocchi.rds")))
    stop("Mancano i file di data/processed/: lanciare prima R/fase1_dati/03_trasforma_dati.R")
  hr  <- readRDS(file.path(pp, "croazia", "hr_destag_2blocchi.rds"))
  cal <- readRDS(file.path(pp, "supporto", "calendario.rds"))
  pre <- !cal$post
  stopifnot(identical(hr$time, cal$time), sum(pre) == T0)

  # Controlli del solo pre: tolte le medie per mese, poi (se std) divisi per la sd
  prepara <- function(liv, std) {
    X <- as.matrix(readRDS(file.path(pp, paste0("controlli_", liv),
                                     paste0("controlli_", liv, "_inflazione_grezza.rds")))[pre, -1])
    m <- cal$mese[pre]
    for (k in 1:12) X[m == k, ] <- sweep(X[m == k, , drop = FALSE], 2, colMeans(X[m == k, , drop = FALSE]))
    if (std) X <- sweep(X, 2, apply(X, 2, sd), "/")
    X
  }

  config <- data.table(pannello = c("divisioni", "gruppi", "gruppi"), k = c(2, 14, 3),
                       uso = c("Bai e Wang, Bai e Ng", "PCR, FarmTreat", "confronto Tab. 14 (Bai-Ng IC_p2)"))
  rumore <- list()
  for (std in c(TRUE, FALSE)) for (liv in unique(config$pannello)) {
    X  <- prepara(liv, std)
    pc <- prcomp(X, center = FALSE, scale. = FALSE)
    quota <- cumsum(pc$sdev^2) / sum(pc$sdev^2)
    for (i in which(config$pannello == liv)) {
      k <- config$k[i]
      F <- pc$x[, 1:k, drop = FALSE]
      reg <- function(s, impulso = TRUE) {
        y <- hr[[s]][pre]
        Z <- if (s == "HR_CP111" && impulso) cbind(F, iva2017 = cal$impulso_CP111_2017[pre]) else F
        summary(lm(y ~ Z))
      }
      r2 <- c(HR_TOTAL = reg("HR_TOTAL")$r.squared, HR_CP111 = reg("HR_CP111")$r.squared)
      r2a <- c(HR_TOTAL = reg("HR_TOTAL")$adj.r.squared, HR_CP111 = reg("HR_CP111")$adj.r.squared)
      r2_noimp <- reg("HR_CP111", impulso = FALSE)$r.squared
      rumore[[length(rumore) + 1]] <- data.table(
        versione = if (std) "standardizzata" else "non standardizzata", pannello = liv,
        N = ncol(X), k = k, uso = config$uso[i],
        var_1 = quota[1], var_3 = quota[3], var_5 = quota[5], var_k = quota[k],
        R2_TOTAL = r2[["HR_TOTAL"]], R2_CP111 = r2[["HR_CP111"]],
        R2adj_TOTAL = r2a[["HR_TOTAL"]], R2adj_CP111 = r2a[["HR_CP111"]],
        R2_CP111_senza_impulso = r2_noimp)
    }
  }
  rumore <- rbindlist(rumore)
  num <- c("var_1", "var_3", "var_5", "var_k", "R2_TOTAL", "R2_CP111", "R2adj_TOTAL", "R2adj_CP111",
           "R2_CP111_senza_impulso")
  rumore[, (num) := lapply(.SD, round, 3), .SDcols = num]
  print(rumore)

  pr <- rumore[versione == "standardizzata"]
  for (i in seq_len(nrow(pr)))
    controlla(sprintf("Rumore (std, %s k=%d): varianza spiegata %% / R2 pre TOTAL / R2 pre CP111",
                      pr$pannello[i], pr$k[i]),
              sprintf("%.1f / %.2f / %.2f", 100 * pr$var_k[i], pr$R2_TOTAL[i], pr$R2_CP111[i]),
              pr$R2_TOTAL[i] > 0.1 && pr$R2_CP111[i] > 0.1)

  # Numero di fattori: IC_p2 di Bai e Ng (2002) e rapporto tra autovalori di
  # Ahn e Horenstein (2013), kmax = 15, per pannello e versione, su due campioni:
  # "intero" 2005-2025 (la PCA di Bai e Wang usa tutti i mesi: e' il criterio
  # che fissa k) e "pre" 2005-2022 (diagnostica). I controlli non sono trattati,
  # quindi usare il post per i fattori e' lecito.
  pannello_intero <- function(liv, std)
    as.matrix(readRDS(file.path(pp, paste0("controlli_", liv),
                                paste0("controlli_", liv, "_destag_", if (std) "std" else "nostd", ".rds")))[, -1])
  nfatt <- list()
  for (campione in c("intero", "pre")) for (std in c(TRUE, FALSE)) for (liv in c("divisioni", "gruppi")) {
    X  <- if (campione == "pre") prepara(liv, std) else pannello_intero(liv, std)
    Tn <- nrow(X); Nn <- ncol(X)
    ev <- eigen(tcrossprod(X) / (Nn * Tn), symmetric = TRUE, only.values = TRUE)$values
    V  <- sapply(0:bai_ng_kmax, function(k) sum(ev[-seq_len(k)]))
    icp2 <- sapply(1:bai_ng_kmax, function(k) log(V[k + 1]) + k * (Nn + Tn) / (Nn * Tn) * log(min(Nn, Tn)))
    er <- ev[1:bai_ng_kmax] / ev[2:(bai_ng_kmax + 1)]
    nfatt[[length(nfatt) + 1]] <- data.table(campione = campione,
      versione = if (std) "standardizzata" else "non standardizzata", pannello = liv, T = Tn, N = Nn,
      k_ICp2 = which.min(icp2), k_ER = which.max(er),
      quota_ev_1_5 = paste(round(100 * ev[1:5] / sum(ev), 1), collapse = " / "),
      ER_1_4 = paste(round(er[1:4], 2), collapse = " / "))
  }
  nfatt <- rbindlist(nfatt)
  print(nfatt)

  # Scree plot sul campione di stima (2005-2025), controlli standardizzati
  dir.create(file.path(path_output, "fase1_dati", "figure"), showWarnings = FALSE, recursive = TRUE)
  png(file.path(path_output, "fase1_dati", "figure", "scree_controlli.png"),
      width = 1600, height = 650, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
  for (liv in c("divisioni", "gruppi")) {
    X  <- pannello_intero(liv, TRUE)
    ev <- eigen(tcrossprod(X), symmetric = TRUE, only.values = TRUE)$values
    q  <- 100 * ev[1:15] / sum(ev)
    k_ic <- nfatt[campione == "intero" & versione == "standardizzata" & pannello == liv, k_ICp2]
    plot(1:15, q, type = "l", col = "grey60", xlab = "component", ylab = "variance explained (%)",
         main = sprintf("%s (N = %d), IC_p2: k = %d", if (liv == "gruppi") "Groups" else "Divisions",
                        ncol(X), k_ic))
    points(1:15, q, pch = 16, col = ifelse(1:15 <= k_ic, "#c0392b", "#1f5fa8"))
  }
  dev.off()

  # Stagionalita' croata: un set di medie contro due blocchi (2005-2012, 2013-2022)
  # Test F sul solo pre, serie grezze; per CP111 con l'impulso di gennaio 2017.
  # Due versioni: (a) non condizionato; (b) condizionato a 3 fattori europei
  # (gruppi standardizzati, PCA sul campione intero): cambio della stagionalita'
  # croata non spiegato dai movimenti comuni europei.
  # Si riporta anche F per ogni anno di break 2008-2018 (la data 2013 e' stata
  # cercata nei dati: il valore critico corretto e' piu' alto di quello standard).
  stag <- list()
  hrg <- readRDS(file.path(pp, "croazia", "hr_inflazione_grezza.rds"))
  mf <- factor(cal$mese[pre]); imp <- cal$impulso_CP111_2017[pre]; an <- cal$anno[pre]
  F3 <- prcomp(pannello_intero("gruppi", TRUE))$x[pre, 1:3]
  for (cond in c("no", "3 fattori")) for (s in c("HR_TOTAL", "HR_CP111")) {
    y <- hrg[[s]][pre]
    W <- cbind(if (s == "HR_CP111") imp, if (cond != "no") F3)   # regressori comuni ai due modelli
    modello <- function(b) if (is.null(W)) lm(y ~ mf:b) else lm(y ~ mf:b + W)
    r <- if (is.null(W)) lm(y ~ mf) else lm(y ~ mf + W)          # un solo set di medie
    F_anno <- sapply(2008:2018, function(a) anova(r, modello(factor(an >= a)))$F[2])
    u <- modello(factor(an >= 2013))
    stag[[paste(cond, s)]] <- data.table(condizionato_ai_fattori = cond, serie = s, F_2013 = anova(r, u)$F[2], p_2013 = anova(r, u)$`Pr(>F)`[2],
                            anno_F_max = (2008:2018)[which.max(F_anno)], F_max = max(F_anno),
                            F_per_anno = paste(paste0(2008:2018, ":", round(F_anno, 2)), collapse = " "),
                            acf12_un_set = acf(resid(r), plot = FALSE)$acf[13],
                            acf12_due_blocchi = acf(resid(u), plot = FALSE)$acf[13])
  }
  stag <- rbindlist(stag)
  print(stag)

  # Grafico delle medie stagionali croate nei due blocchi
  medie <- readRDS(file.path(pp, "croazia", "hr_medie_stagionali_2blocchi.rds"))
  dir.create(file.path(path_output, "fase1_dati", "figure"), showWarnings = FALSE, recursive = TRUE)
  png(file.path(path_output, "fase1_dati", "figure", "medie_stagionali_hr.png"),
      width = 1600, height = 650, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
  for (s in c("HR_TOTAL", "HR_CP111")) {
    m1 <- medie[serie == s & blocco == 1, media]; m2 <- medie[serie == s & blocco == 2, media]
    plot(1:12, m1, type = "b", pch = 16, col = "#1f5fa8", ylim = range(c(m1, m2, 0)),
         xaxt = "n", xlab = "", ylab = "average monthly change (pp)", main = s)
    axis(1, 1:12, month.abb, las = 2); abline(h = 0, col = "grey60")
    lines(1:12, m2, type = "b", pch = 17, col = "#c0392b")
    legend("topright", c("2005-2012", "2013-2022"), col = c("#1f5fa8", "#c0392b"),
           pch = c(16, 17), lty = 1, bty = "n")
  }
  dev.off()

  ris <- rbindlist(risultati)
  print(ris, nrows = Inf)
  out_dir <- file.path(path_output, "fase1_dati")
  dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
  fwrite(ris, file.path(out_dir, "verifica_dati.csv"))
  fwrite(rumore, file.path(out_dir, "rumore_serie_croate.csv"))
  fwrite(nfatt, file.path(out_dir, "numero_fattori.csv"))
  fwrite(stag, file.path(out_dir, "stagionalita_hr_break.csv"))
  if (any(ris$esito == "NO")) message("ATTENZIONE: alcuni controlli non sono superati")
}

# =====================================================================
# 06_diagnostiche_fattori.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Diagnostiche sulla struttura fattoriale dei controlli (memorandum v2.12,
# Sez. 8.7; step 1b.4 della scaletta). Solo controlli, quindi nessun problema
# di firewall: si puo' usare anche il post. Due pannelli (divisioni, gruppi)
# e due versioni (standardizzata, non standardizzata).
#
#   1. Forza dei fattori: scree plot; per i primi 5 fattori su quante serie,
#      paesi e voci caricano (R2 di ogni serie sul singolo fattore).
#   2. Correlazione dei residui: |corr| medio tra serie dello stesso paese
#      contro paesi diversi (per i gruppi anche stessa divisione), k = 2, 3, 4.
#   3. Stabilita' dei caricamenti: PCA su 2005-2020 e 2021-2025, correlazione
#      generalizzata di Pelger e Xiong (2022) in [0, k]; riferimento:
#      2005-2012 contro 2013-2020.
#   4. Cambio di regime (Ahn e Luciani, 2024): rapporto tra 1o e 2o autovalore
#      su finestre mobili di 5 e 10 anni, mese per mese.
#
# Input:  data/processed/controlli_*/controlli_*_destag_{std,nostd}.rds
#         (lanciare prima R/fase1_dati/03_trasforma_dati.R)
# Output: output/fase1_dati/diagnostiche_fattori/*.csv e figure/*.png
# Da eseguire dalla cartella principale del progetto. Tempo: circa 1 minuto.
# =====================================================================
passo_06_diagnostiche_fattori <- function() {
  library(data.table)

  pp      <- "data/processed"
  out_dir <- "output/fase1_dati/diagnostiche_fattori"
  fig_dir <- file.path(out_dir, "figure")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  cal  <- readRDS(file.path(pp, "supporto", "calendario.rds"))
  anno <- cal$anno
  livelli  <- c(divisioni = "divisioni", gruppi = "gruppi")
  versioni <- c(std = "standardizzata", nostd = "non standardizzata")

  leggi <- function(liv, v) {
    d <- readRDS(file.path(pp, paste0("controlli_", liv), paste0("controlli_", liv, "_destag_", v, ".rds")))
    stopifnot(identical(d$time, cal$time))
    as.matrix(d[, -1])
  }
  # Prepara un sotto-periodo: centra e, nella versione std, ristandardizza
  prepara <- function(X, v) if (v == "std") scale(X) else scale(X, scale = FALSE)

  # Correlazione generalizzata (Pelger e Xiong, 2022, Sez. 6): tra 0 e k
  gen_corr <- function(L1, L2)
    sum(diag(solve(crossprod(L1), crossprod(L1, L2)) %*% solve(crossprod(L2), crossprod(L2, L1))))

  forza <- residui <- stabil <- regime <- autov <- list()

  for (liv in livelli) for (v in names(versioni)) {
    X  <- prepara(leggi(liv, v), v)
    TT <- nrow(X); N <- ncol(X)
    ids  <- colnames(X)
    paese <- sub("_.*", "", ids)
    voce  <- sub("^[A-Z]{2}_", "", ids)
    divi  <- substr(voce, 1, 4)                      # CP01, CP02, ...
    sv <- svd(X, nu = 10, nv = 10)
    ev <- sv$d^2
    autov[[paste(liv, v)]] <- data.table(pannello = liv, versione = versioni[[v]], fattore = 1:10,
                                         quota_varianza = ev[1:10] / sum(ev),
                                         rapporto_succ = ev[1:10] / ev[2:11])

    # 1. Forza: R2 di ogni serie sul solo fattore j (fattori ortogonali)
    Fj <- sv$u[, 1:5] * sqrt(TT)
    r2 <- cor(Fj, X)^2
    forza[[paste(liv, v)]] <- rbindlist(lapply(1:5, function(j) {
      r <- r2[j, ]; sel <- r > 0.05
      pc <- tapply(r, paese, sum); pd <- tapply(r, divi, sum)
      data.table(pannello = liv, versione = versioni[[v]], fattore = j,
                 quota_varianza = ev[j] / sum(ev),
                 serie_R2_sopra_005 = sum(sel), quota_serie = mean(sel),
                 paesi_toccati = uniqueN(paese[sel]),
                 R2_medio = mean(r),
                 paese_top = names(which.max(pc)), quota_paese_top = max(pc) / sum(r),
                 divisione_top = names(which.max(pd)), quota_divisione_top = max(pd) / sum(r))
    }))

    # 2. Correlazione dei residui dopo k fattori
    # (nomi diversi dalle colonne della tabella, per non confonderli dentro data.table)
    M_paese <- outer(paese, paese, "==")
    M_div   <- outer(divi, divi, "==")
    residui[[paste(liv, v)]] <- rbindlist(lapply(2:4, function(k) {
      E <- X - sv$u[, 1:k] %*% diag(sv$d[1:k], nrow = k) %*% t(sv$v[, 1:k])
      C <- abs(cor(E)); diag(C) <- NA
      m <- function(sel) mean(C[sel], na.rm = TRUE)
      data.table(pannello = liv, versione = versioni[[v]], k = k,
                 stesso_paese = m(M_paese), paesi_diversi = m(!M_paese),
                 stesso_paese_stessa_div  = if (liv == "gruppi") m(M_paese & M_div) else NA_real_,
                 stesso_paese_div_diversa = if (liv == "gruppi") m(M_paese & !M_div) else NA_real_,
                 paesi_diversi_stessa_div = if (liv == "gruppi") m(!M_paese & M_div) else NA_real_)
    }), fill = TRUE)

    # 3. Stabilita' dei caricamenti: PCA separate sui due periodi
    Xr <- leggi(liv, v)
    carichi <- function(righe, k) {
      s <- svd(prepara(Xr[righe, ], v), nu = 0, nv = k)
      s$v[, 1:k, drop = FALSE] %*% diag(s$d[1:k], nrow = k)
    }
    periodi <- list(
      "riferimento: 2005-2012 vs 2013-2020" = list(anno <= 2012, anno >= 2013 & anno <= 2020),
      "2005-2020 vs 2021-2025"              = list(anno <= 2020, anno >= 2021))
    stabil[[paste(liv, v)]] <- rbindlist(lapply(names(periodi), function(p) rbindlist(lapply(1:5, function(k)
      data.table(pannello = liv, versione = versioni[[v]], confronto = p, k = k,
                 corr_generalizzata = gen_corr(carichi(periodi[[p]][[1]], k), carichi(periodi[[p]][[2]], k)))))))


    # 4. Cambio di regime: finestre mobili di 60 e 120 mesi che finiscono nel mese t
    regime[[paste(liv, v)]] <- rbindlist(lapply(c(60, 120), function(w) rbindlist(lapply(w:TT, function(t) {
      e <- svd(prepara(Xr[(t - w + 1):t, ], v), nu = 0, nv = 0)$d^2
      data.table(pannello = liv, versione = versioni[[v]], finestra_anni = w / 12,
                 fine_finestra = cal$time[t], rapporto_ev1_ev2 = e[1] / e[2],
                 quota_ev1 = e[1] / sum(e))
    }))))
  }

  forza   <- rbindlist(forza);   residui <- rbindlist(residui)
  regime  <- rbindlist(regime);  autov   <- rbindlist(autov)
  stabil  <- rbindlist(stabil)[, quota_di_k := corr_generalizzata / k]

  # Sintesi del cambio di regime: media del rapporto prima e dopo gennaio 2021
  regime_sintesi <- regime[, .(media_fino_2020 = mean(rapporto_ev1_ev2[fine_finestra < as.Date("2021-01-01")]),
                               media_dal_2021  = mean(rapporto_ev1_ev2[fine_finestra >= as.Date("2021-01-01")]),
                               massimo = max(rapporto_ev1_ev2),
                               mese_massimo = fine_finestra[which.max(rapporto_ev1_ev2)],
                               valore_dic_2025 = rapporto_ev1_ev2[.N]),
                           by = .(pannello, versione, finestra_anni)]

  # --- Figure --------------------------------------------------------------
  png(file.path(fig_dir, "scree_due_versioni.png"), width = 1600, height = 650, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
  for (liv in livelli) {
    a <- autov[pannello == liv]
    plot(1:10, 100 * a[versione == "standardizzata", quota_varianza], type = "b", pch = 16,
         col = "#1f5fa8", ylim = c(0, 100 * max(a$quota_varianza)), xlab = "component",
         ylab = "variance explained (%)", main = if (liv == "gruppi") "Groups" else "Divisions")
    lines(1:10, 100 * a[versione == "non standardizzata", quota_varianza], type = "b", pch = 17, col = "#c0392b")
    legend("topright", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"),
           pch = c(16, 17), lty = 1, bty = "n")
  }
  dev.off()

  png(file.path(fig_dir, "regime_rapporto_autovalori.png"), width = 1600, height = 1100, res = 160)
  par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
  for (liv in livelli) for (v in versioni) {
    r <- regime[pannello == liv & versione == v]
    plot(r[finestra_anni == 5, fine_finestra], r[finestra_anni == 5, rapporto_ev1_ev2], type = "l",
         col = "#1f5fa8", lwd = 1.5, ylim = range(r$rapporto_ev1_ev2), xlab = "end of window",
         ylab = "eigenvalue 1 / eigenvalue 2",
         main = paste(if (liv == "gruppi") "Groups" else "Divisions", "-",
                      if (v == "standardizzata") "standardised" else "non-standardised"))
    lines(r[finestra_anni == 10, fine_finestra], r[finestra_anni == 10, rapporto_ev1_ev2],
          col = "#c0392b", lwd = 1.5)
    abline(v = as.Date("2021-01-01"), lty = 2, col = "grey40")
    legend("topleft", c("5-year window", "10-year window"), col = c("#1f5fa8", "#c0392b"),
           lwd = 1.5, bty = "n")
  }
  dev.off()

  # --- Salvataggio e stampa ----------------------------------------------
  fwrite(autov,   file.path(out_dir, "1_autovalori.csv"))
  fwrite(forza,   file.path(out_dir, "1_forza_fattori.csv"))
  fwrite(residui, file.path(out_dir, "2_correlazione_residui.csv"))
  fwrite(stabil,  file.path(out_dir, "3_stabilita_caricamenti.csv"))
  fwrite(regime,  file.path(out_dir, "4_regime_finestre_mobili.csv"))
  fwrite(regime_sintesi, file.path(out_dir, "4_regime_sintesi.csv"))

  options(width = 200)
  cat("\n1. Forza dei fattori\n");            print(forza, digits = 3)
  cat("\n2. Correlazione dei residui\n");     print(residui, digits = 3)
  cat("\n3. Stabilita' dei caricamenti\n");   print(stabil, digits = 3)
  cat("\n4. Cambio di regime (sintesi)\n");   print(regime_sintesi, digits = 3)
}

# --- Esecuzione dei passi, in ordine --------------------------------------
esegui_passo(passo_01_download_hicp)
esegui_passo(passo_03_trasforma_dati)
esegui_passo(passo_02_verifica_dati)
esegui_passo(passo_06_diagnostiche_fattori)
