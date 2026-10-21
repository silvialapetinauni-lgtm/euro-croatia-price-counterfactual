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
# Da lanciare dalla cartella principale del repository.
# =====================================================================

library(data.table)
source("R/config.R")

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
    r2 <- sapply(c("HR_TOTAL", "HR_CP111"), function(s) {
      y <- hr[[s]][pre]
      Z <- if (s == "HR_CP111") cbind(F, iva2017 = cal$impulso_CP111_2017[pre]) else F
      summary(lm(y ~ Z))$r.squared
    })
    rumore[[length(rumore) + 1]] <- data.table(
      versione = if (std) "standardizzata" else "non standardizzata", pannello = liv,
      N = ncol(X), k = k, uso = config$uso[i],
      var_1 = quota[1], var_3 = quota[3], var_5 = quota[5], var_k = quota[k],
      R2_TOTAL = r2[["HR_TOTAL"]], R2_CP111 = r2[["HR_CP111"]])
  }
}
rumore <- rbindlist(rumore)
num <- c("var_1", "var_3", "var_5", "var_k", "R2_TOTAL", "R2_CP111")
rumore[, (num) := lapply(.SD, round, 3), .SDcols = num]
print(rumore)

pr <- rumore[versione == "standardizzata"]
for (i in seq_len(nrow(pr)))
  controlla(sprintf("Rumore (std, %s k=%d): varianza spiegata %% / R2 pre TOTAL / R2 pre CP111",
                    pr$pannello[i], pr$k[i]),
            sprintf("%.1f / %.2f / %.2f", 100 * pr$var_k[i], pr$R2_TOTAL[i], pr$R2_CP111[i]),
            pr$R2_TOTAL[i] > 0.1 && pr$R2_CP111[i] > 0.1)

ris <- rbindlist(risultati)
print(ris, nrows = Inf)
out_dir <- file.path(path_output, "fase1_dati")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
fwrite(ris, file.path(out_dir, "verifica_dati.csv"))
fwrite(rumore, file.path(out_dir, "rumore_serie_croate.csv"))
if (any(ris$esito == "NO")) message("ATTENZIONE: alcuni controlli non sono superati")
