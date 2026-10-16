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
#         data/processed/README.md
# Non tocca data/processed/dati_preparati.rds (versione v2.8).
# Prima volta: install.packages("data.table")
# Da eseguire dalla cartella principale del progetto.
# =====================================================================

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
salva <- function(d, nome) {
  saveRDS(d, file.path(out_dir, paste0(nome, ".rds")))
  fwrite(d, file.path(out_dir, paste0(nome, ".csv")))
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
  benchmark_CP111_destag             = largo(destag$benchmark_CP111),
  calendario                         = calendario,
  deviazioni_standard_controlli      = sd_tab,
  elenco_serie                       = elenco,
  elenco_serie_scartate              = scartate)
for (n in names(file_out)) salva(file_out[[n]], n)

# --- README -------------------------------------------------------------
n_p <- sapply(pannelli, length)
readme <- c(
  "# Dati trasformati (MEMORANDUM v2.11)",
  "",
  paste0("Prodotti da `R/fase1_dati/03_trasforma_dati.R` il ", format(Sys.Date(), "%d/%m/%Y"),
         " a partire da `data/raw/hicp_minr_I25.rds`. Ogni file e' salvato in `.rds` e `.csv`."),
  "Formato largo: una riga per mese (gen 2005 - dic 2025, 252 mesi), colonna `time` e una colonna per serie (`PAESE_VOCE`).",
  "Variazioni mensili: y_t = 100 * (log P_t - log P_{t-1}), in punti percentuali.",
  "",
  "| File | Contenuto |",
  "|---|---|",
  "| `hr_inflazione_grezza` | HR_TOTAL e HR_CP111, variazioni mensili non destagionalizzate |",
  "| `hr_destag_2blocchi` | HR_TOTAL e HR_CP111 meno le medie stagionali a due blocchi (non standardizzate) |",
  "| `hr_medie_stagionali_2blocchi` | formato lungo (serie, blocco, mese, media): le 24 medie per serie, per tornare ai livelli |",
  paste0("| `controlli_gruppi_destag_nostd` | ", n_p["gruppi"], " gruppi ECOICOP (`CPxxx`) dei 25 paesi, destagionalizzati su tutto il campione (media 0) |"),
  "| `controlli_gruppi_destag_std` | come sopra, divisi per la deviazione standard 2005-2025 (media 0, sd 1) |",
  paste0("| `controlli_divisioni_destag_nostd` | ", n_p["divisioni"], " divisioni ECOICOP (`CPxx`) dei 25 paesi, destagionalizzate su tutto il campione |"),
  "| `controlli_divisioni_destag_std` | come sopra, standardizzate (media 0, sd 1) |",
  "| `controlli_gruppi_inflazione_grezza` | gruppi, variazioni mensili non destagionalizzate (per ricalcolare tutto nella CV) |",
  "| `controlli_divisioni_inflazione_grezza` | divisioni, variazioni mensili non destagionalizzate |",
  paste0("| `benchmark_TOTAL_destag` | TOTAL dei ", n_p["benchmark_TOTAL"], " paesi, destagionalizzato su tutto il campione, non standardizzato |"),
  paste0("| `benchmark_CP111_destag` | CP111 dei ", n_p["benchmark_CP111"], " paesi, destagionalizzato su tutto il campione, non standardizzato |"),
  "| `calendario` | time, anno, mese, post (TRUE da gen 2023), blocco_hr (1 = 2005-2012, 2 = dal 2013), impulso_CP111_2017 |",
  "| `deviazioni_standard_controlli` | formato lungo (pannello, serie, media, sd) delle serie destagionalizzate usate per `std` |",
  "| `elenco_serie` | serie incluse in ogni pannello (gruppi, divisioni, benchmark_TOTAL, benchmark_CP111) |",
  "| `elenco_serie_scartate` | serie scartate per incompletezza, con il motivo |",
  "",
  "## Scelte",
  "",
  paste("Completezza: una serie (coppia paese x voce) e' tenuta se ha tutti i livelli da dicembre 2004 a",
        "dicembre 2025, positivi; si scarta solo quella serie, non la voce negli altri paesi.",
        "Croazia (HR_TOTAL, HR_CP111): 12 medie per mese di calendario in due blocchi, 2005-2012 e",
        "2013-2022 (break dell'ingresso nell'UE), calcolate solo sul pre (fino a dicembre 2022); i mesi",
        "del post non entrano in nessuna media e usano le medie del blocco 2. Per HR_CP111 gennaio 2017",
        "(aumento dell'IVA sulla ristorazione) e' escluso dalla media dei gennaio del blocco 2, ma resta",
        "nella serie ed e' destagionalizzato; nessun gradino di livello per CP111 (lo sostituiscono le",
        "medie a blocchi). Controlli e benchmark: un solo set di 12 medie su tutto il campione 2005-2025,",
        "senza break (non sono trattati). Standardizzazione solo dei controlli (media 0, sd 1 su",
        "2005-2025); serie croate e benchmark restano in punti percentuali. Nella CV la",
        "standardizzazione e la destagionalizzazione vanno ricalcolate in ogni finestra a partire dai",
        "file `*_inflazione_grezza`."),
  "",
  "`dati_preparati.rds`, se presente, e' la versione precedente (v2.8) e non e' prodotto da questo script.")
writeLines(readme, file.path(out_dir, "README.md"))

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

# 7. Medie stagionali croate
cat("\n7. Medie stagionali croate (punti percentuali):\n")
print(dcast(medie_stag_hr, mese ~ serie + blocco, value.var = "media"), digits = 3)
gen <- medie_stag_hr[serie == "HR_TOTAL" & mese == 1, media]
esito(sprintf("7. HR_TOTAL gennaio: blocco 1 = %.3f, blocco 2 = %.3f (atteso + / -)", gen[1], gen[2]),
      gen[1] > 0 && gen[2] < 0)
