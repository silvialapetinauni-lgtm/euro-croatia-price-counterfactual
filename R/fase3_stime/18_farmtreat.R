# =====================================================================
# 18_farmtreat.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.2: FarmTreat (Fan, Masini e Medeiros, 2022) su TOTAL
# (memorandum v2.15, Sez. 9.3 e 9.10; scelte in docs/scelte_cv.md,
# sezioni 1, 5 e 8).
#
#   1. Fattori dai controlli ai GRUPPI (file destag, 1.113 serie), PCA su
#      gen 2005 - dic 2025; k = 14 (std, principale) e k = 21 (nostd, confronto).
#   2. OLS della Croazia su (1, f_t) nel pre (fino a dic 2022).
#   3. Lasso del residuo croato sui residui idiosincratici dei controlli, nel
#      pre, penalita' dal BIC (al massimo n/4 serie), come nella CV.
#   4. Controfattuale = (1, f_t)' b + theta' u_t; effetto mensile = osservato -
#      controfattuale; effetto cumulato sul livello = somma degli effetti
#      mensili (come gli errori sul livello della CV, script 08).
#   5. Inferenza a blocchi (scelte_cv.md, sezione 8): i residui del pre
#      (osservato - controfattuale, gen 2005 - dic 2022) si tagliano in 181
#      blocchi di 36 mesi consecutivi; per ogni h la distribuzione dei residui
#      (mensili e cumulati) sui 181 blocchi da' la banda al 95% e il p-value.
#   6. Test all'impatto (gen 2023, scelte_cv.md, sezioni 4 e 5): t = effetto /
#      RMSE a h = 1 della CV di FarmTreat, p empirico (1 + #{|e| >= |effetto|})
#      / (n + 1). Solo std. TOTAL (test principale) e CP111 (per lo step 3.5).
#
# Controllo PRIMA delle stime: con la fine del pre a dicembre 2019 e i dati
# trattati come all'origine 61 della CV, la stessa funzione deve ritrovare le
# 36 previsioni di FarmTreat della CV (k = 14 std, k = 21 nostd, TOTAL e
# CP111). Se non coincidono, lo script si ferma.
#
# Input:  data/processed/controlli_gruppi/controlli_gruppi_destag_{std,nostd}.rds
#         data/processed/croazia/hr_destag_2blocchi.rds
#         data/processed/supporto/calendario.rds
#         output/fase2_cv/previsioni_cv.rds, output/fase2_cv/rmse_cv.csv
#         per il controllo: *_inflazione_grezza.rds
# Output: output/fase3_stime/farmtreat_mensile.csv   (percorso mensile e cumulato, con bande)
#         output/fase3_stime/farmtreat_sintesi.csv   (impatto, cumulati dic 2023 / dic 2025, media)
#         output/fase3_stime/farmtreat_lasso.csv     (serie scelte dal lasso)
#         output/fase3_stime/figure/farmtreat_TOTAL.png
#         output/fase3_stime/controlli_18_farmtreat.txt
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "fase3_stime")
dir.create(file.path(out_dir, "figure"), recursive = TRUE, showWarnings = FALSE)
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
k_ft <- c(std = 14L, nostd = 21L)          # dalla CV (step 2.5, scelte_cv.md sezione 1)

# --- FarmTreat -------------------------------------------------------------------
# Z: controlli (righe = mesi, gia' destagionalizzati e standardizzati o centrati)
# y: serie croata destagionalizzata (usata solo sui mesi pre)
# D: eventuale impulso (CP111, gennaio 2017), colonna lunga quanto Z
# Restituisce il controfattuale su tutti i mesi di Z e le serie scelte dal lasso.
farmtreat <- function(Z, y, pre, k, standardizza, D = NULL) {
  n  <- nrow(Z)
  sv <- svd(Z, nu = k, nv = k)
  F  <- sv$u * sqrt(n)                                       # 1. fattori, F'F/n = I
  U  <- Z - sv$u %*% (sv$d[1:k] * t(sv$v))                   #    residui idiosincratici
  X  <- cbind(1, F, D)
  b  <- lm.fit(X[pre, , drop = FALSE], y[pre])$coefficients  # 2. OLS sul pre
  r  <- y[pre] - drop(X[pre, , drop = FALSE] %*% b)
  fit <- glmnet(U[pre, , drop = FALSE], r, lambda.min.ratio = 0.01, nlambda = 100,
                standardize = standardizza)                  # 3. lasso, penalita' dal BIC
  m   <- length(pre)
  bic <- m * log((1 - fit$dev.ratio) * fit$nulldev / m) + fit$df * log(m)
  bic[fit$df > m / 4] <- Inf
  j   <- which.min(bic)
  th  <- fit$beta[, j]
  cf  <- drop(X %*% b) + drop(predict(fit, U, s = fit$lambda[j]))   # 4. controfattuale
  list(cf = cf, lambda = fit$lambda[j], theta = th[th != 0])
}

# --- Dati ------------------------------------------------------------------------
ctrl_nostd <- leggi("controlli_gruppi", "controlli_gruppi_destag_nostd.rds")
ctrl_std   <- leggi("controlli_gruppi", "controlli_gruppi_destag_std.rds")
hr   <- leggi("croazia", "hr_destag_2blocchi.rds")
cal  <- leggi("supporto", "calendario.rds")
date <- as.Date(ctrl_nostd$time)
stopifnot(identical(as.Date(ctrl_std$time), date), identical(as.Date(hr$time), date),
          identical(as.Date(cal$time), date), date[1] == sample_start, max(date) == sample_end,
          ncol(ctrl_nostd) - 1 == 1113, !anyNA(hr))
X_ctrl <- as.matrix(ctrl_nostd[, -1])
Z <- list(std = scale(X_ctrl), nostd = scale(X_ctrl, scale = FALSE))
stopifnot(max(abs(Z$std - as.matrix(ctrl_std[, -1]))) < 1e-10)

pre  <- which(date <= last_pre)
post <- which(date >= treatment_date & date <= sample_end)
T1   <- length(post)
stopifnot(length(pre) == 216, T1 == 36, date[post[1]] == as.Date("2023-01-01"))
imp17 <- cbind(imp17 = as.numeric(cal$impulso_CP111_2017 == 1))
stopifnot(sum(imp17) == 1, date[imp17[, 1] == 1] == as.Date("2017-01-01"))
y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
D_di <- list(TOTAL = NULL, CP111 = imp17)

prev_cv <- as.data.table(readRDS(file.path(path_output, "fase2_cv", "previsioni_cv.rds")))[
  metodo == "FarmTreat" & ((versione == "std" & k == k_ft["std"]) | (versione == "nostd" & k == k_ft["nostd"]))]

sink(file.path(out_dir, "controlli_18_farmtreat.txt"), split = TRUE)
cat("=== Controlli di 18_farmtreat.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- 0. Controllo con la data finta: fine del pre a dicembre 2019 ----------------------------
# Come all'origine 61 della CV: controlli destagionalizzati (e standardizzati) su
# gen 2005 - dic 2022, PCA su quei 216 mesi; Croazia destagionalizzata a due
# blocchi con le medie fino a dicembre 2019 e nessun dato croato dopo.
o_cv <- which(date == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
mese <- as.integer(format(date, "%m"))
grezza <- as.matrix(leggi("controlli_gruppi", "controlli_gruppi_inflazione_grezza.rds")[, -1])
stopifnot(identical(colnames(grezza), colnames(X_ctrl)))
Xc <- grezza[1:e_cv, ]
for (mm in 1:12) {
  sel <- mese[1:e_cv] == mm
  Xc[sel, ] <- sweep(Xc[sel, , drop = FALSE], 2, colMeans(Xc[sel, , drop = FALSE]))
}
hr_g <- leggi("croazia", "hr_inflazione_grezza.rds")[as.Date(time) <= as.Date("2019-12-01")]
stopifnot(nrow(hr_g) == o_cv)
blocco_g <- ifelse(as.integer(format(as.Date(hr_g$time), "%Y")) <= 2012, 1L, 2L)
hr_destag_cv <- function(s) {
  y   <- hr_g[[paste0("HR_", s)]]
  est <- if (s == "CP111") imp17[1:o_cv, 1] == 0 else rep(TRUE, o_cv)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- blocco_g == b & mese[1:o_cv] == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  c(out, rep(NA_real_, cv_horizon))                       # niente Croazia dopo l'origine
}
cat("0. Data finta (fine del pre a dicembre 2019 = origine 61 della CV)\n")
c0 <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(names(k_ft), function(v) {
  D  <- if (s == "CP111") imp17[1:e_cv, , drop = FALSE] else NULL
  ft <- farmtreat(scale(Xc, center = TRUE, scale = v == "std"), hr_destag_cv(s), 1:o_cv,
                  k_ft[[v]], v == "std", D)
  cv <- prev_cv[serie == s & versione == v & data_origine == as.Date("2019-12-01")][order(h)]
  stopifnot(nrow(cv) == cv_horizon, identical(as.Date(cv$mese), date[(o_cv + 1):e_cv]))
  data.table(serie = s, versione = v, k = k_ft[[v]],
             diff_max = max(abs(ft$cf[(o_cv + 1):e_cv] - cv$previsto)))
}))))
print(c0, row.names = FALSE, digits = 3)
ok0 <- all(c0$diff_max < 1e-8)
cat("   esito:", if (ok0) "OK (coincide con la CV)" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!ok0) { sink(); stop("Controllo con la data finta non superato: nessuna stima.") }

# --- 1-5. Stima su TOTAL, std e nostd ----------------------------------------------------------
# Blocchi: i 216 residui del pre in 181 finestre di 36 mesi consecutivi (righe = blocchi)
blocchi <- function(v) t(sapply(seq_len(length(v) - T1 + 1), function(s) v[s:(s + T1 - 1)]))
p_blocchi <- function(stat, B) (1 + colSums(abs(B) >= rep(abs(stat), each = nrow(B)))) / (nrow(B) + 1)

stime <- lapply(names(k_ft), function(v) {
  ft  <- farmtreat(Z[[v]], y_hr$TOTAL, pre, k_ft[[v]], v == "std")
  eff <- y_hr$TOTAL[post] - ft$cf[post]
  cum <- cumsum(eff)
  B   <- blocchi(y_hr$TOTAL[pre] - ft$cf[pre])               # 181 x 36, residui mensili
  Bc  <- t(apply(B, 1, cumsum))                              # 181 x 36, residui cumulati
  q   <- function(M, p) apply(M, 2, quantile, probs = p, names = FALSE)
  list(ft = ft, B = B, Bc = Bc, mensile = data.table(
    serie = "TOTAL", versione = v, k = k_ft[[v]], mese = date[post], h = seq_len(T1),
    osservato = y_hr$TOTAL[post], controfattuale = ft$cf[post], effetto = eff,
    # banda al 95%: effetto meno i quantili 97,5% e 2,5% dei residui dei blocchi
    banda_inf = eff - q(B, 0.975), banda_sup = eff - q(B, 0.025), p_blocchi = p_blocchi(eff, B),
    cumulato = cum, cum_banda_inf = cum - q(Bc, 0.975), cum_banda_sup = cum - q(Bc, 0.025),
    cum_p_blocchi = p_blocchi(cum, Bc)))
})
names(stime) <- names(k_ft)
mensile <- rbindlist(lapply(stime, `[[`, "mensile"))

cat("1. Blocchi:", nrow(stime$std$B), "finestre di", ncol(stime$std$B), "mesi (attese 181 x 36)\n")
cat("   residui del pre: media", format(mean(stime$std$B[, 1]), digits = 2),
    "(std; deve essere circa 0)\n\n")
ok1 <- nrow(stime$std$B) == 181

cat("2. Scala dei residui del pre (blocchi) contro l'errore della CV, TOTAL std, sul livello\n")
rmse_cv <- fread(file.path(path_output, "fase2_cv", "rmse_cv.csv"))[metodo == "FarmTreat" & k == 14 & versione == "std"]
print(data.table(h = c(1, 12, 36),
                 rms_blocchi = apply(stime$std$Bc[, c(1, 12, 36)], 2, function(x) sqrt(mean(x^2))),
                 rmse_cv = rmse_cv[serie == "TOTAL"][match(c(1, 12, 36), h), rmse]),
      row.names = FALSE, digits = 3)
cat("   (i blocchi coprono 2005-2022, gli errori della CV solo 2015-2022)\n\n")

# --- 6. Test all'impatto, gennaio 2023, solo std ------------------------------------------------
impatto <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) {
  ft  <- if (s == "TOTAL") stime$std$ft else farmtreat(Z$std, y_hr$CP111, pre, k_ft[["std"]], TRUE, imp17)
  eff <- y_hr[[s]][post[1]] - ft$cf[post[1]]
  e   <- prev_cv[serie == s & versione == "std" & h == 1]
  if (s == "CP111") e <- e[mese != as.Date("2017-01-01")]     # senza la finestra con gennaio 2017
  e    <- e[, vero - previsto]
  rmse <- sqrt(mean(e^2))
  stopifnot(length(e) == if (s == "TOTAL") 61 else 60,
            abs(rmse - rmse_cv[serie == s & h == 1, rmse]) < 1e-5)
  data.table(serie = s, versione = "std", quantita = "impatto_gen2023", stima = eff,
             banda_inf = NA_real_, banda_sup = NA_real_,
             osservato = y_hr[[s]][post[1]], controfattuale = ft$cf[post[1]],
             rmse_cv_h1 = rmse, soglia = qnorm(0.975) * rmse, t = eff / rmse,
             p_value = (1 + sum(abs(e) >= abs(eff))) / (length(e) + 1), n_errori = length(e),
             metodo_p = "empirico sulla CV")
}))
cat("3. RMSE a h = 1 ricalcolato dagli errori della CV = rmse_cv.csv: OK (61 errori TOTAL, 60 CP111)\n\n")

# --- Sintesi: impatto, cumulato a dic 2023 e dic 2025, effetto medio sui 36 mesi --------------
cumulati <- rbindlist(lapply(names(stime), function(v) {
  m <- stime[[v]]$mensile
  rbind(
    m[h %in% c(12, 36), .(serie, versione,
                          quantita = ifelse(h == 12, "cumulato_dic2023", "cumulato_dic2025"),
                          stima = cumulato, banda_inf = cum_banda_inf, banda_sup = cum_banda_sup,
                          p_value = cum_p_blocchi)],
    m[h == 36, .(serie, versione, quantita = "effetto_medio_36_mesi", stima = cumulato / T1,
                 banda_inf = cum_banda_inf / T1, banda_sup = cum_banda_sup / T1,
                 p_value = cum_p_blocchi)])
}))
cumulati[, `:=`(n_errori = 181L, metodo_p = "blocchi del pre")]
sintesi <- rbind(impatto, cumulati, fill = TRUE)

lasso <- rbindlist(lapply(names(stime), function(v) {
  th <- stime[[v]]$ft$theta
  data.table(serie = "TOTAL", versione = v, k = k_ft[[v]], lambda = stime[[v]]$ft$lambda,
             n_selezionate = length(th),
             serie_selezionate = if (length(th)) names(th) else NA_character_,
             coefficiente = if (length(th)) unname(th) else NA_real_)
}))
cat("4. Lasso sul pre vero (TOTAL)\n")
print(lasso, row.names = FALSE, digits = 3)
cat("\nSintesi: 0 =", ok0, "| 1 =", ok1, "\n")
sink()
stopifnot(ok0, ok1)

# --- Salvataggio --------------------------------------------------------------------------------
arrotonda <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}
fwrite(arrotonda(copy(mensile)), file.path(out_dir, "farmtreat_mensile.csv"))
fwrite(arrotonda(copy(sintesi)), file.path(out_dir, "farmtreat_sintesi.csv"))
fwrite(arrotonda(copy(lasso)),   file.path(out_dir, "farmtreat_lasso.csv"))

# --- Figura: percorso mensile e cumulato, TOTAL std ---------------------------------------------
m <- stime$std$mensile
png(file.path(out_dir, "figure", "farmtreat_TOTAL.png"), width = 1800, height = 700, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1))
pannello <- function(y, lo, hi, titolo, ylab) {
  plot(m$mese, y, type = "n", ylim = range(lo, hi, 0), xlab = "", ylab = ylab, main = titolo)
  polygon(c(m$mese, rev(m$mese)), c(lo, rev(hi)), col = "#1f5fa833", border = NA)
  abline(h = 0, col = "grey40")
  lines(m$mese, y, type = "o", pch = 16, cex = 0.6, lwd = 1.5, col = "#1f5fa8")
}
pannello(m$effetto, m$banda_inf, m$banda_sup, "FarmTreat, TOTAL: monthly effect",
         "observed - counterfactual (p.p.)")
pannello(m$cumulato, m$cum_banda_inf, m$cum_banda_sup, "FarmTreat, TOTAL: cumulative effect (price level)",
         "percentage points")
invisible(dev.off())

cat("\nScritti farmtreat_mensile.csv, farmtreat_sintesi.csv, farmtreat_lasso.csv,",
    "figure/farmtreat_TOTAL.png in", out_dir, "\n")
