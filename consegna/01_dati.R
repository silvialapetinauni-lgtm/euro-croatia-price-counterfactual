# =========================================================================
# 01_dati.R
# Fase 1 - Dati: download da Eurostat e trasformazioni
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

# --- Esecuzione dei passi, in ordine --------------------------------------
esegui_passo(passo_01_download_hicp)
esegui_passo(passo_03_trasforma_dati)
