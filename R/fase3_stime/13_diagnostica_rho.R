# =====================================================================
# 13_diagnostica_rho.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.0: diagnostica della rotazione di Bai e Ng, PRIMA di
# qualsiasi stima sulla Croazia (memorandum v2.15, Sez. 9.4; regola in
# docs/scelte_cv.md, sezione 2).
#
#   PCA tall: solo i controlli (divisioni), gennaio 2005 - dicembre 2025.
#   PCA wide: controlli + serie croata, solo gennaio 2005 - dicembre 2022,
#             con la Croazia trattata come nella CV (scelta 1 di Bai e Ng:
#             standardizzata con media e sd del pre nella versione std,
#             solo centrata nella nostd; per CP111 gennaio 2017 e' una cella
#             mancante).
#   k = 2. Si riportano le correlazioni canoniche rho_1 >= rho_2 tra i due
#   fattori tall e i due wide, sui mesi pre, e l'R^2 (non centrato) della
#   rotazione per fattore.
#   Regola (solo TOTAL, versione std): rho_2 >= 0,71 -> Bai e Ng nel testo;
#   altrimenti in appendice. CP111 e versione nostd: solo descrittivi.
#
# Controllo di coerenza: con la fine del pre fittizia a dicembre 2019 (e il
# blocco tall fino a dicembre 2022, come l'origine 61 della CV) la stessa
# funzione deve ritrovare le correlazioni di output/fase2_cv/diagnostica_bai_ng.csv.
#
# VIETATO in questo step: controfattuali, effetti o qualsiasi quantita' croata
# dopo dicembre 2022. Le serie croate si troncano al pre subito dopo la lettura;
# la funzione calcola solo la rotazione, non la parte comune croata.
#
# Input:  data/processed/controlli_divisioni/controlli_divisioni_destag_{std,nostd}.rds
#         data/processed/croazia/hr_destag_2blocchi.rds        (solo i mesi del pre)
#         per il controllo: *_inflazione_grezza.rds e output/fase2_cv/diagnostica_bai_ng.csv
# Output: output/fase3_stime/diagnostica_rho.csv
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase3_stime")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

soglia_rho2 <- 1 / sqrt(2)                 # 0,71: rho_2^2 >= 0,5
k <- k_bai_wang                            # 2
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- Rotazione tall-wide (solo diagnostica) -------------------------------------
# Stessi passi della funzione bai_ng di R/fase2_cv/07_cv_previsioni.R fino alla
# rotazione; NON calcola la parte comune croata ne' il controfattuale.
#   Zt: controlli del blocco tall (gia' destagionalizzati, centrati e, nella
#       versione std, standardizzati sui mesi del blocco tall)
#   y:  serie croata destagionalizzata, solo mesi del pre (1..o)
pca_fl <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
}
rotazione <- function(Zt, y, standardizza, salta = integer(0)) {
  o   <- length(y)
  stopifnot(o <= nrow(Zt))
  N   <- ncol(Zt)
  sv  <- svd(Zt, nu = k, nv = k)
  Ft  <- sv$u[, 1:k, drop = FALSE] * sqrt(nrow(Zt))
  Lt  <- sv$v[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], k) / sqrt(nrow(Zt))
  oss <- setdiff(seq_len(o), salta)
  sc  <- if (standardizza) sd(y[oss]) else 1
  yc  <- (y - mean(y[oss])) / sc
  w   <- pca_fl(cbind(Zt[oss, , drop = FALSE], yc[oss]), k)
  Lw  <- w$L[1:N, , drop = FALSE]
  B   <- solve(crossprod(Lw), crossprod(Lw, Lt))
  r2  <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
  cc  <- cancor(Ft[oss, , drop = FALSE], w$F)$cor
  data.table(rho1 = cc[1], rho2 = cc[2], r2_f1 = r2[1], r2_f2 = r2[2], mesi_pre = length(oss))
}

# --- 1. Stima vera: tall 2005-2025, wide 2005-2022 ---------------------------------
ctrl <- list(std   = leggi("controlli_divisioni", "controlli_divisioni_destag_std.rds"),
             nostd = leggi("controlli_divisioni", "controlli_divisioni_destag_nostd.rds"))
date_tall <- as.Date(ctrl$nostd$time)
stopifnot(identical(as.Date(ctrl$std$time), date_tall), identical(names(ctrl$std), names(ctrl$nostd)),
          date_tall[1] == sample_start, max(date_tall) == sample_end, ncol(ctrl$nostd) - 1 == 325)
X_tall <- as.matrix(ctrl$nostd[, -1])
# controlli centrati (nostd) o standardizzati (std) sul blocco tall, come nella CV;
# la versione std coincide con il file controlli_divisioni_destag_std
Z_tall <- list(std = scale(X_tall), nostd = scale(X_tall, scale = FALSE))
stopifnot(max(abs(Z_tall$std - as.matrix(ctrl$std[, -1]))) < 1e-10)

# Serie croate: SOLO i mesi del pre (fino a dicembre 2022), subito dopo la lettura
hr <- leggi("croazia", "hr_destag_2blocchi.rds")
hr <- hr[as.Date(time) <= last_pre]
stopifnot(nrow(hr) == 216, max(as.Date(hr$time)) == last_pre,
          identical(as.Date(hr$time), date_tall[seq_len(nrow(hr))]))
mese_iva <- which(as.Date(hr$time) == as.Date("2017-01-01"))

stima <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v)
  data.table(serie = s, versione = v,
             rotazione(Z_tall[[v]], hr[[paste0("HR_", s)]], standardizza = v == "std",
                       salta = if (s == "CP111") mese_iva else integer(0)))))))
stima[, `:=`(campione = "fase3: tall 2005-2025, wide 2005-2022", mesi_tall = nrow(X_tall))]
stima[, ruolo := fifelse(serie == "TOTAL" & versione == "std", "regola", "descrittivo")]
stima[, esito_regola := fifelse(ruolo == "regola",
                                fifelse(rho2 >= soglia_rho2, "rho2 >= 0,71: Bai e Ng nel testo",
                                        "rho2 < 0,71: Bai e Ng in appendice"), "")]

# --- 2. Controllo di coerenza: fine del pre fittizia a dicembre 2019 --------------------
# Come l'origine 61 della CV: tall fino a dicembre 2022 (= origine + 36), controlli
# destagionalizzati e standardizzati su quei mesi; Croazia a due blocchi con le medie
# calcolate fino a dicembre 2019 e troncata a dicembre 2019.
o_cv <- which(date_tall == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
grezza <- leggi("controlli_divisioni", "controlli_divisioni_inflazione_grezza.rds")
stopifnot(identical(names(grezza), names(ctrl$nostd)), identical(as.Date(grezza$time), date_tall))
mese_tall <- as.integer(format(date_tall, "%m"))
destag_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  m <- mese_tall[1:e]
  for (mm in 1:12) {
    sel <- m == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
Xc <- destag_ctrl(as.matrix(grezza[, -1]), e_cv)
hr_g <- leggi("croazia", "hr_inflazione_grezza.rds")
hr_g <- hr_g[as.Date(time) <= as.Date("2019-12-01")]       # solo fino alla fine del pre fittizia
stopifnot(nrow(hr_g) == o_cv)
anno_g <- as.integer(format(as.Date(hr_g$time), "%Y"))
mese_g <- as.integer(format(as.Date(hr_g$time), "%m"))
iva_g  <- as.Date(hr_g$time) == as.Date("2017-01-01")
hr_destag_cv <- function(s) {
  y <- hr_g[[paste0("HR_", s)]]
  est <- if (s == "CP111") !iva_g else rep(TRUE, length(y))
  blocco <- ifelse(anno_g <= 2012, 1L, 2L)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- blocco == b & mese_g == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  out
}
controllo <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v)
  data.table(serie = s, versione = v,
             rotazione(scale(Xc, center = TRUE, scale = v == "std"), hr_destag_cv(s), standardizza = v == "std",
                       salta = if (s == "CP111") which(iva_g) else integer(0)))))))
cv <- fread(file.path(path_output, "fase2_cv", "diagnostica_bai_ng.csv"))[as.Date(data_origine) == as.Date("2019-12-01")]
cfr <- merge(controllo, cv[, .(serie, versione, cv_rho1 = cc1, cv_rho2 = cc2, cv_r2_f1 = r2_f1, cv_r2_f2 = r2_f2)],
             by = c("serie", "versione"))
cfr[, max_diff := pmax(abs(rho1 - cv_rho1), abs(rho2 - cv_rho2), abs(r2_f1 - cv_r2_f1), abs(r2_f2 - cv_r2_f2))]
ok_cv <- nrow(cfr) == 4 && all(cfr$max_diff < 1e-8)
controllo[, `:=`(campione = "controllo: tall 2005-2022, wide 2005-2019 (origine 61 della CV)",
                 mesi_tall = e_cv, ruolo = "controllo", esito_regola = "")]

# --- Salvataggio e sintesi ---------------------------------------------------------------
ris <- rbind(stima, controllo)
setcolorder(ris, c("campione", "serie", "versione", "ruolo", "rho1", "rho2", "r2_f1", "r2_f2",
                   "mesi_tall", "mesi_pre", "esito_regola"))
num <- c("rho1", "rho2", "r2_f1", "r2_f2")
fwrite(copy(ris)[, (num) := lapply(.SD, round, 4), .SDcols = num], file.path(out_dir, "diagnostica_rho.csv"))

cat("Diagnostica della rotazione di Bai e Ng (k = 2, divisioni)\n\n")
print(stima[, .(serie, versione, ruolo, rho1 = round(rho1, 3), rho2 = round(rho2, 3),
                r2_f1 = round(r2_f1, 3), r2_f2 = round(r2_f2, 3), esito_regola)], row.names = FALSE)
cat("\nControllo con fine del pre a dicembre 2019 (= CV, origine 61): differenza massima",
    format(max(cfr$max_diff), digits = 3), "->", if (ok_cv) "OK" else "NON SUPERATO", "\n")
stopifnot(ok_cv)
