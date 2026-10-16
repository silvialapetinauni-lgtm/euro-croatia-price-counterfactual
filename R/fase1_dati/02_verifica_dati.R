# =====================================================================
# 02_verifica_dati.R
# Verifica che i dati scaricati con 01_download_hicp.R siano adatti
# all'analisi del memorandum (campioni, donor pool, CV, placebo, pesi,
# struttura fattoriale). Non modifica i dati.
#
# Output: output/fase1_dati/verifica_dati.csv (un controllo per riga, OK/NO)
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

ris <- rbindlist(risultati)
print(ris, nrows = Inf)
out_dir <- file.path(path_output, "fase1_dati")
dir.create(out_dir, showWarnings = FALSE, recursive = TRUE)
fwrite(ris, file.path(out_dir, "verifica_dati.csv"))
if (any(ris$esito == "NO")) message("ATTENZIONE: alcuni controlli non sono superati")
