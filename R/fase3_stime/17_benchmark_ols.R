# =====================================================================
# 17_benchmark_ols.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.4: benchmark OLS a bassa dimensione (memorandum v2.15,
# Sez. "Benchmark a bassa dimensione"; scaletta, Fase 3, step 3.4).
#
#   y_t = alpha + sum_c beta_c x_{c,t} [+ delta * impulso_gen2017] + u_t,  t = gen 2005 - dic 2022
#   - y: serie croata destagionalizzata a due blocchi (hr_destag_2blocchi), punti
#     percentuali, mai standardizzata.
#   - x: la stessa voce nei 25 paesi (benchmark_TOTAL_destag, benchmark_CP111_destag),
#     con costante; niente ritardi, niente vincoli, niente standardizzazione.
#   - CP111: gennaio 2017 escluso dalla media dei gennaio (gia' nel file
#     hr_destag_2blocchi) e impulso nella regressione pre, che nella previsione
#     vale 0: esattamente come nello script 07 (memorandum: "Impulso a gennaio
#     2017 per CP111").
#   - Stima sui 216 mesi del pre; previsione dei 36 mesi gen 2023 - dic 2025.
#   - Effetto mese per mese = Croazia vera - previsione OLS.
#   NON si calcolano t, p-value ed effetti cumulati (step 3.5).
#
# Stessa funzione della CV: ols_prev non si riscrive, si prende dal codice dello
# script 07 (e' definita dentro il ciclo delle origini e usa dalla chiusura o, y,
# D, Df, tf). Anche dati e trasformazioni per la data finta (hr_destag,
# destag_ctrl, X_bench) vengono dallo script 07, eseguendone solo la parte che
# precede il ciclo della CV (come lo script 12).
#
# Controlli, PRIMA delle stime (se uno fallisce lo script si ferma):
#   A. data finta: fine del pre a dicembre 2019, dati trattati come all'origine 61
#      della CV -> le 36 previsioni OLS_benchmark di previsioni_cv.rds, TOTAL e CP111;
#   B. i file destag usati qui = trasformazioni dello script 07 con l'origine a
#      dicembre 2022 (Croazia) e su tutto il campione (benchmark);
#   C. regola d'oro: con i dati croati del post (grezzi e destagionalizzati)
#      sostituiti da numeri casuali, previsione e coefficienti non cambiano.
#
# Input:  data/processed/croazia/hr_destag_2blocchi.rds
#         data/processed/benchmark/benchmark_{TOTAL,CP111}_destag.rds
#         data/processed/supporto/calendario.rds
#         output/fase2_cv/previsioni_cv.rds (controllo A)
#         R/fase2_cv/07_cv_previsioni.R (funzioni e dati grezzi, senza il ciclo)
# Output: output/fase3_stime/benchmark_ols_mensile.csv
#         output/fase3_stime/benchmark_ols_coefficienti.csv
#         output/fase3_stime/benchmark_ols_sintesi.csv
#         output/fase3_stime/controlli_17_benchmark_ols.txt
#         output/fase3_stime/figure/benchmark_ols_TOTAL.png
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

# --- Dati, funzioni e ols_prev dello script 07 (senza il ciclo della CV) ----------
# Tutto in un ambiente a parte, per non sovrascrivere out_dir, leggi, ecc.
script07 <- parse("R/fase2_cv/07_cv_previsioni.R", keep.source = FALSE)
is_def <- function(x, nome) is.call(x) && identical(x[[1]], as.name("<-")) &&
  identical(x[[2]], as.name(nome))
inizio_cv <- which(sapply(script07, is_def, nome = "cv_versione"))
stopifnot(length(inizio_cv) == 1)
s07 <- new.env()
for (x in script07[seq_len(inizio_cv - 1)]) eval(x, envir = s07)

# la definizione di ols_prev, cercata nel corpo di cv_versione
trova_def <- function(x, nome) {
  if (is_def(x, nome)) return(list(x))
  if (is.call(x) || is.expression(x)) return(unlist(lapply(as.list(x), trova_def, nome = nome),
                                                    recursive = FALSE))
  NULL
}
def_ols_prev <- trova_def(script07[[inizio_cv]], "ols_prev")
stopifnot(length(def_ols_prev) == 1)
def_ols_prev <- def_ols_prev[[1]]
# ols_prev con la sua chiusura: o (ultimo mese di stima), y (mesi 1..o), D e Df
# (impulso nella stima e nella previsione), tf (mesi previsti)
crea_ols_prev <- function(o, y, D, Df, tf) {
  eval(def_ols_prev)
  ols_prev
}
# impulso come nello script 07: solo per CP111, nella previsione vale 0
impulso <- function(s, o, e, tf) {
  D <- matrix(numeric(0), e, 0)
  if (s == "CP111" && any(s07$imp17[1:o])) D <- cbind(imp17 = as.numeric(s07$imp17[1:e]))
  Df <- D
  if (ncol(D) > 0) Df[tf, ] <- 0
  list(D = D, Df = Df)
}

# Benchmark OLS su una serie: stima sui mesi 1..o, previsione dei mesi tf.
# R: predittori (mesi 1..e), y: serie croata (si usano solo i mesi 1..o).
# Restituisce la previsione di ols_prev e, per il report, coefficienti e
# residui della stessa regressione.
benchmark_ols <- function(s, R, y, o, tf) {
  e  <- nrow(R)
  im <- impulso(s, o, e, tf)
  op <- crea_ols_prev(o, y[1:o], im$D, im$Df, tf)
  r  <- op(R)
  X  <- cbind(costante = 1, R, im$D)[1:o, , drop = FALSE]
  b  <- lm.fit(X, y[1:o])$coefficients
  pred_b <- drop(cbind(1, R, im$Df)[tf, , drop = FALSE] %*% b)   # stessa previsione dai coefficienti
  list(pred = r$pred, res = r$res, b = b, X = X, D = im$D, pred_b = pred_b)
}

serie_hr <- c("TOTAL", "CP111")
out_dir <- file.path(path_output, "fase3_stime")
fig_dir <- file.path(out_dir, "figure")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- Dati della Fase 3 (file destag) ----------------------------------------------------
hr  <- leggi("croazia", "hr_destag_2blocchi.rds")
ben <- list(TOTAL = leggi("benchmark", "benchmark_TOTAL_destag.rds"),
            CP111 = leggi("benchmark", "benchmark_CP111_destag.rds"))
cal <- leggi("supporto", "calendario.rds")
date <- as.Date(cal$time)
TT  <- length(date)
T0  <- sum(date <= last_pre)
tf  <- (T0 + 1):TT
X_b <- lapply(serie_hr, function(s) as.matrix(ben[[s]][, paste0(donor_countries, "_", s), with = FALSE]))
names(X_b) <- serie_hr
Y   <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
stopifnot(identical(as.Date(hr$time), date), all(sapply(ben, function(d) identical(as.Date(d$time), date))),
          T0 == 216, length(tf) == 36, date[1] == sample_start, date[T0] == last_pre,
          date[tf[1]] == treatment_date, date[TT] == sample_end,
          all(sapply(X_b, ncol) == 25), !anyNA(unlist(Y)), !anyNA(unlist(X_b)),
          identical(s07$date, date))

prev_cv <- as.data.table(readRDS(file.path(path_output, "fase2_cv", "previsioni_cv.rds")))[
  metodo == "OLS_benchmark"]

sink(file.path(out_dir, "controlli_17_benchmark_ols.txt"), split = TRUE)
cat("=== Controlli di 17_benchmark_ols.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")
ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }

# --- A. Data finta: fine del pre a dicembre 2019 = origine 61 della CV -------------------
o_cv  <- which(date == as.Date("2019-12-01"))
e_cv  <- o_cv + cv_horizon
tf_cv <- (o_cv + 1):e_cv
cat("A. Data finta (fine del pre a dicembre 2019 = origine 61 della CV): OLS_benchmark\n")
cA <- rbindlist(lapply(serie_hr, function(s) {
  y  <- s07$hr_destag(s, o_cv)
  y[-(1:o_cv)] <- NA_real_                                 # nessun dato croato dopo l'origine
  r  <- benchmark_ols(s, s07$destag_ctrl(s07$X_bench[[s]], e_cv), y, o_cv, tf_cv)
  rbindlist(lapply(c("std", "nostd"), function(v) {
    cv <- prev_cv[serie == s & versione == v & origine == 61][order(h)]
    stopifnot(nrow(cv) == cv_horizon, identical(as.Date(cv$mese), date[tf_cv]))
    data.table(serie = s, versione_cv = v, impulso = ncol(r$D) > 0, mesi_stima = nrow(r$X),
               diff_previsione = max(abs(r$pred - cv$previsto)))
  }))
}))
print(cA, row.names = FALSE, digits = 3)
okA <- all(cA$diff_previsione < 1e-10)
cat("   esito:", if (okA) "OK (coincide con la CV)" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okA) ferma("Controllo A (data finta) non superato: nessuna stima.")

# --- B. File destag = trasformazioni dello script 07 -----------------------------------
cat("B. File destag della Fase 3 = trasformazioni dello script 07\n")
cB <- rbindlist(lapply(serie_hr, function(s) data.table(
  serie = s,
  croazia_hr_destag_origine_dic2022 = max(abs(s07$hr_destag(s, T0) - Y[[s]])),
  benchmark_destag_ctrl_2005_2025 = max(abs(s07$destag_ctrl(s07$X_bench[[s]], TT) - X_b[[s]])))))
print(cB, row.names = FALSE, digits = 3)
okB <- all(cB[, -1] < 1e-10)
cat("   esito:", if (okB) "OK" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okB) ferma("Controllo B non superato: nessuna stima.")

# --- Stime ---------------------------------------------------------------------------
stime <- lapply(setNames(serie_hr, serie_hr), function(s) benchmark_ols(s, X_b[[s]], Y[[s]], T0, tf))

# --- C. Regola d'oro: post croato casuale ------------------------------------------------
cat("C. Regola d'oro: dati croati del post sostituiti da numeri casuali\n")
set.seed(20230101)
Y_hr_vero <- s07$Y_hr
s07$Y_hr[tf, ] <- matrix(rnorm(length(tf) * ncol(s07$Y_hr), sd = 5), length(tf))
cC <- rbindlist(lapply(serie_hr, function(s) {
  y_f <- Y[[s]]
  y_f[tf] <- rnorm(length(tf), sd = 5)                     # file destag con post casuale
  r1 <- benchmark_ols(s, X_b[[s]], y_f, T0, tf)
  y_g <- s07$hr_destag(s, T0)                              # destag ricalcolata dai grezzi con post casuale
  r2 <- benchmark_ols(s, X_b[[s]], y_g, T0, tf)
  data.table(serie = s,
             diff_previsione_destag_casuale = max(abs(r1$pred - stime[[s]]$pred)),
             diff_coef_destag_casuale = max(abs(r1$b - stime[[s]]$b)),
             diff_pre_grezzi_casuali = max(abs(y_g[1:T0] - Y[[s]][1:T0])),
             diff_previsione_grezzi_casuali = max(abs(r2$pred - stime[[s]]$pred)))
}))
s07$Y_hr <- Y_hr_vero
print(cC, row.names = FALSE, digits = 3)
okC <- all(cC[, -1] == 0)
cat("   esito:", if (okC) "OK (identici, differenza 0)" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okC) ferma("Controllo C (regola d'oro) non superato: nessuna stima salvata.")

# --- D. Controlli sulle stime -----------------------------------------------------------
cat("D. Stime: rango pieno, nessun NA nei 36 mesi del post, residuo nullo a gennaio 2017 (CP111)\n")
i17 <- which(date == as.Date("2017-01-01"))
cD <- rbindlist(lapply(serie_hr, function(s) {
  r <- stime[[s]]
  data.table(serie = s, mesi_stima = nrow(r$X), parametri = ncol(r$X), rango = qr(r$X)$rank,
             coef_NA = sum(is.na(r$b)), previsioni = length(r$pred), NA_post = sum(is.na(r$pred)),
             NA_effetto = sum(is.na(Y[[s]][tf] - r$pred)),
             residuo_gen2017 = r$res[i17],
             diff_pred_coef = max(abs(r$pred_b - r$pred)))
}))
print(cD, row.names = FALSE, digits = 3)
okD <- all(cD$mesi_stima == T0, cD$rango == cD$parametri, cD$coef_NA == 0, cD$previsioni == 36,
           cD$NA_post == 0, cD$NA_effetto == 0, abs(cD[serie == "CP111", residuo_gen2017]) < 1e-10,
           cD$diff_pred_coef < 1e-10)
cat("   esito:", if (okD) "OK" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okD) ferma("Controllo D non superato.")

# --- Sintesi del pre ---------------------------------------------------------------------
# R^2 e RMSE sui mesi "osservati" del pre: per CP111 senza gennaio 2017, che l'impulso
# toglie dalla stima (residuo 0); per TOTAL tutti i 216 mesi.
sintesi <- rbindlist(lapply(serie_hr, function(s) {
  r   <- stime[[s]]
  oss <- if (ncol(r$D) > 0) setdiff(seq_len(T0), i17) else seq_len(T0)
  u   <- r$res[oss]
  yo  <- Y[[s]][oss]
  n   <- length(oss)
  p   <- ncol(r$X) - ncol(r$D)                             # costante + 25 paesi
  r2  <- 1 - sum(u^2) / sum((yo - mean(yo))^2)
  data.table(serie = s, mesi_pre = T0, impulso_gen2017 = ncol(r$D) > 0, n_oss = n,
             n_parametri = ncol(r$X), r2_pre = r2, r2_adj_pre = 1 - (1 - r2) * (n - 1) / (n - p),
             rmse_pre = sqrt(mean(u^2)), sd_y_pre = sd(yo),
             mesi_post = length(tf), NA_post = sum(is.na(r$pred)))
}))
cat("Sintesi del pre (R^2 e RMSE sui mesi osservati; CP111 senza gennaio 2017)\n")
print(sintesi, row.names = FALSE, digits = 4)
cat("\n")
sink()

# --- Salvataggio ---------------------------------------------------------------------
mensile <- rbindlist(lapply(serie_hr, function(s) data.table(
  serie = s, mese = date[tf], croazia_vera = Y[[s]][tf], previsione_ols = stime[[s]]$pred,
  effetto = Y[[s]][tf] - stime[[s]]$pred)))
stopifnot(nrow(mensile) == 72, !anyNA(mensile))
num <- c("croazia_vera", "previsione_ols", "effetto")
fwrite(copy(mensile)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "benchmark_ols_mensile.csv"))

coef <- rbindlist(lapply(serie_hr, function(s) {
  b <- stime[[s]]$b
  data.table(serie = s, coefficiente = sub(paste0("_", s, "$"), "", names(b)), stima = round(unname(b), 6))
}))
fwrite(coef, file.path(out_dir, "benchmark_ols_coefficienti.csv"))

num <- c("r2_pre", "r2_adj_pre", "rmse_pre", "sd_y_pre")
fwrite(copy(sintesi)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "benchmark_ols_sintesi.csv"))

# --- Figura: TOTAL, Croazia vera contro controfattuale OLS ---------------------------------
# Stile delle figure del progetto (R base, 1600 px, res = 160, colori di 16_figure_bai_ng.R).
# Dal 2020: nel pre la linea del benchmark e' il valore stimato (in campione), nel post
# il controfattuale (fuori campione).
s   <- "TOTAL"
da  <- which(date >= as.Date("2020-01-01"))
fit <- rep(NA_real_, TT)
fit[1:T0] <- Y[[s]][1:T0] - stime[[s]]$res
fit[tf]   <- stime[[s]]$pred
png(file.path(fig_dir, "benchmark_ols_TOTAL.png"), width = 1600, height = 800, res = 160)
par(mar = c(4, 4, 3, 1))
yr <- range(c(Y[[s]][da], fit[da]))
yr[2] <- yr[2] + 0.18 * diff(yr)                           # spazio per la legenda
plot(range(date[da]), yr, type = "n", xlab = "month",
     ylab = "monthly inflation, seasonally adjusted (pp)",
     main = "TOTAL: Croatia vs. OLS benchmark counterfactual (25 countries)")
rect(treatment_date - 15, yr[1] - 1, max(date) + 15, yr[2] + 1, col = "grey92", border = NA)
abline(h = 0, lty = 3, col = "grey60")
abline(v = treatment_date - 15, lty = 2, col = "grey40")
lines(date[da], Y[[s]][da], type = "o", pch = 16, cex = 0.5, col = "#1f5fa8", lwd = 1.5)
pre_da <- da[da <= T0]
lines(date[pre_da], fit[pre_da], col = "#c0392b", lwd = 1.2, lty = 3)
lines(date[tf], fit[tf], col = "#c0392b", lwd = 1.8, lty = 2)
legend("topleft", c("Croatia, actual", "OLS benchmark: in-sample fit (pre)",
                    "OLS benchmark: counterfactual (post, Jan 2023 - Dec 2025)"),
       col = c("#1f5fa8", "#c0392b", "#c0392b"), lwd = c(1.5, 1.2, 1.8), lty = c(1, 3, 2),
       pch = c(16, NA, NA), bty = "n", cex = 0.85)
invisible(dev.off())

cat("Scritti benchmark_ols_{mensile,coefficienti,sintesi}.csv, controlli_17_benchmark_ols.txt,",
    "figure/benchmark_ols_TOTAL.png in", out_dir, "\n")
