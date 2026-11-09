# =====================================================================
# 14_bai_wang.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.1: Bai e Wang (2026) alle divisioni, k = 2 (memorandum
# v2.15, Sez. 9.1, 9.2, 9.5, 9.8, 9.9; scelte in docs/scelte_cv.md, sezioni
# 5 e 6, tag scelte-congelate-2026-10-28).
#
#   1. PCA sui controlli (divisioni, file destag, k = 2) su gen 2005 - dic 2025.
#   2. OLS della Croazia su (1, f_t) nel pre (fino a dic 2022): a(0), lambda(0)
#      (per CP111 anche l'impulso di gennaio 2017).
#   3. OLS della Croazia su (1, f_t) nel post (gen 2023 - dic 2025): a(1), lambda(1).
#   4. tau*_t = [a(1) - a(0)] + [lambda(1) - lambda(0)]' f_t, mese per mese.
#   5. Intervallo al 95% (Proposizione 1, App. A.2 del paper):
#      V_t = c_t' (S0 + S1) c_t + dl' Var(f_t) dl, S_d sandwich HAC di Newey e
#      West (Bartlett, L = floor(4 (T/100)^(2/9)), senza correzione per i gradi
#      di liberta'), Var(f_t) = (1/N) Q^-1 S_t Q^-1 con Q dai caricamenti stimati.
#   6. Effetto medio sui 36 mesi del post con la sua varianza (aggiunta nostra).
#   7. Test t su a(1) - a(0) = 0 e F classico di Chow per un break a gen 2023.
#   8. Scomposizione di tau*_t: parte dalla costante e parte dai caricamenti.
#   9. Versione con sola costante (aggiunta nostra): regressione unica 2005-2025
#      di y su (1, f_t, dummy post), HAC su 252 mesi.
#   Passi 1-9 su TOTAL, versione std (principale) e nostd (confronto).
#   Test all'impatto (robustezza per lo step 3.2, solo std, TOTAL e CP111):
#      controfattuale y(0) = a(0) + lambda(0)' f a gennaio 2023, effetto
#      osservato - previsto, t con l'RMSE a h = 1 della CV di Bai e Wang e
#      p-value empirico (1 + #{|e| >= |effetto|}) / (n + 1) sui suoi errori.
#   Robustezza in appendice: k = 1 (Ahn e Horenstein), solo stime puntuali.
#   NON si calcola il cumulato a dicembre 2023 o 2025 (solo FarmTreat).
#
# Controllo con la data finta, PRIMA delle stime: con fine del pre a dicembre
# 2019 e i dati trattati come all'origine 61 della CV (controlli
# destagionalizzati e standardizzati su 2005-2022, PCA su quei 216 mesi, medie
# croate fino a dicembre 2019), le stesse funzioni devono ritrovare le 36
# previsioni di Bai e Wang pre della CV e i loro a(0), lambda(0). Se non
# coincidono, lo script si ferma.
#
# Input:  data/processed/controlli_divisioni/controlli_divisioni_destag_{std,nostd}.rds
#         data/processed/croazia/hr_destag_2blocchi.rds
#         data/processed/supporto/calendario.rds
#         output/fase2_cv/previsioni_cv.rds, output/fase2_cv/rmse_cv.csv
#         per il controllo: *_inflazione_grezza.rds
# Output: output/fase3_stime/bai_wang_mensile.csv     (tau*_t, intervalli, scomposizione)
#         output/fase3_stime/bai_wang_sintesi.csv     (effetto medio, test, sola costante, impatto, k = 1)
#         output/fase3_stime/bai_wang_coefficienti.csv
#         output/fase3_stime/controlli_14_bai_wang.txt
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase3_stime")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
z95 <- qnorm(0.975)

# --- Funzioni -------------------------------------------------------------------
# Lag di Newey e West (1994), per ogni regressione (scelte_cv.md, sezione 6.1)
lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))

# Sandwich HAC dei coefficienti OLS: (X'X)^-1 S (X'X)^-1, kernel di Bartlett,
# senza correzione per i gradi di liberta'
hac_vcov <- function(X, u, L = lag_nw(nrow(X))) {
  g <- X * u
  S <- crossprod(g)
  for (l in seq_len(L)) {
    G <- crossprod(g[-(1:l), , drop = FALSE], g[1:(nrow(g) - l), , drop = FALSE])
    S <- S + (1 - l / (L + 1)) * (G + t(G))
  }
  B <- solve(crossprod(X))
  B %*% S %*% B
}
# Varianza di lungo periodo (Bartlett) di una serie a media zero
lrv_nw <- function(u, L = lag_nw(length(u))) {
  n <- length(u)
  v <- sum(u^2) / n
  for (l in seq_len(L)) v <- v + 2 * (1 - l / (L + 1)) * sum(u[-(1:l)] * u[1:(n - l)]) / n
  v
}

# PCA dei controlli con F'F / T = I (come nella CV): Z ~ F L', residui idiosincratici E
pca_bw <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  F  <- sv$u[, 1:k, drop = FALSE] * sqrt(nrow(Z))
  L  <- sv$v[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], k) / sqrt(nrow(Z))
  list(F = F, L = L, E = Z - F %*% t(L))
}

ols <- function(X, y) {
  b <- drop(solve(crossprod(X), crossprod(X, y)))
  list(b = b, u = drop(y - X %*% b))
}

# Regressione di un regime: y su (1, f_t[, D]) sui mesi idx. Restituisce i
# coefficienti (a, lambda) e la loro HAC, senza l'eventuale impulso.
regime <- function(F, y, idx, D = NULL) {
  X <- cbind(1, F[idx, , drop = FALSE])
  if (!is.null(D)) X <- cbind(X, D[idx, , drop = FALSE])
  r <- ols(X, y[idx])
  q <- ncol(F) + 1
  list(b = r$b[1:q], V = hac_vcov(X, r$u)[1:q, 1:q, drop = FALSE], u = r$u, n = length(idx),
       L = lag_nw(length(idx)), b_tutti = r$b)
}

# Controfattuale y(0) = a(0) + lambda(0)' f_t sui mesi idx
controfattuale <- function(F, r0, idx) drop(cbind(1, F[idx, , drop = FALSE]) %*% r0$b)

# Var(f_t) della Proposizione 1 (App. A.2): (1/N) Q^-1 S_t Q^-1, per ogni mese di idx
var_fattori <- function(p, idx) {
  N  <- nrow(p$L)
  Qi <- solve(crossprod(p$L) / N)
  lapply(idx, function(t) Qi %*% (crossprod(p$L, p$L * p$E[t, ]^2) / N) %*% Qi / N)
}

# Bai e Wang completo su una serie: passi 2-9
bai_wang <- function(p, y, pre, post, D = NULL) {
  F  <- p$F
  r0 <- regime(F, y, pre, D)
  r1 <- regime(F, y, post)
  db <- r1$b - r0$b
  C  <- cbind(1, F[post, , drop = FALSE])
  dl <- db[-1]
  Vf <- vapply(var_fattori(p, post), function(V) drop(t(dl) %*% V %*% dl), numeric(1))
  Vr <- rowSums((C %*% (r0$V + r1$V)) * C)
  mensile <- data.table(
    t = post, osservato = y[post], controfattuale_pre = controfattuale(F, r0, post),
    tau_star = drop(C %*% db), parte_costante = db[1],
    parte_caricamenti = drop(F[post, , drop = FALSE] %*% dl), v_reg = Vr, v_f = Vf)
  mensile[, se := sqrt(v_reg + v_f)]
  mensile[, `:=`(ic_inf = tau_star - z95 * se, ic_sup = tau_star + z95 * se)]

  # effetto medio sui 36 mesi
  cb <- colMeans(C)
  med <- list(stima = sum(cb * db), v_reg = drop(t(cb) %*% (r0$V + r1$V) %*% cb),
              v_f = sum(Vf) / length(post)^2,
              # proprieta' esatte (scelte_cv.md, sezione 6.2)
              chk_i = abs(sum(cb * db) - mean(y[post] - controfattuale(F, r0, post))),
              chk_ii = abs(drop(t(cb) %*% r1$V %*% cb) - lrv_nw(r1$u, r1$L) / length(post)))

  # test t su a(1) - a(0)
  se_a <- sqrt(r0$V[1, 1] + r1$V[1, 1])

  # F classico di Chow per un break all'inizio del post (y su (1, f_t), stessi mesi)
  idx <- c(pre, post)
  q   <- ncol(F) + 1
  rss_r <- sum(ols(cbind(1, F[idx, , drop = FALSE]), y[idx])$u^2)
  rss_u <- sum(r0$u^2) + sum(r1$u^2)
  df2 <- length(idx) - 2 * q
  Fch <- ((rss_r - rss_u) / q) / (rss_u / df2)

  # sola costante: y su (1, f_t, dummy post) su tutti i mesi, lambda comune
  dpost <- as.numeric(idx %in% post)
  Xs <- cbind(1, F[idx, , drop = FALSE], post = dpost)
  if (!is.null(D)) Xs <- cbind(Xs, D[idx, , drop = FALSE])
  rs <- ols(Xs, y[idx])
  Ls <- lag_nw(length(idx))
  Vs <- hac_vcov(Xs, rs$u, Ls)

  list(r0 = r0, r1 = r1, mensile = mensile, medio = med,
       diff_a = list(stima = db[1], se = se_a),
       chow = list(F = Fch, df1 = q, df2 = df2, p = pf(Fch, q, df2, lower.tail = FALSE)),
       sola_costante = list(stima = unname(rs$b["post"]), se = sqrt(Vs["post", "post"]), L = Ls,
                            n = length(idx)))
}

# --- Dati ---------------------------------------------------------------------------
ctrl <- list(std   = leggi("controlli_divisioni", "controlli_divisioni_destag_std.rds"),
             nostd = leggi("controlli_divisioni", "controlli_divisioni_destag_nostd.rds"))
date <- as.Date(ctrl$nostd$time)
hr   <- leggi("croazia", "hr_destag_2blocchi.rds")
cal  <- leggi("supporto", "calendario.rds")
stopifnot(identical(as.Date(ctrl$std$time), date), identical(as.Date(hr$time), date),
          identical(as.Date(cal$time), date), date[1] == sample_start, max(date) == sample_end,
          ncol(ctrl$nostd) - 1 == 325, !anyNA(hr))
X_ctrl <- as.matrix(ctrl$nostd[, -1])
Z <- list(std = scale(X_ctrl), nostd = scale(X_ctrl, scale = FALSE))
stopifnot(max(abs(Z$std - as.matrix(ctrl$std[, -1]))) < 1e-10)

pre  <- which(date <= last_pre)
post <- which(date >= treatment_date & date <= sample_end)
stopifnot(length(pre) == 216, length(post) == 36, date[post[1]] == as.Date("2023-01-01"))
imp17 <- cbind(imp17 = as.numeric(cal$impulso_CP111_2017 == 1))
stopifnot(sum(imp17) == 1, date[imp17[, 1] == 1] == as.Date("2017-01-01"))
y_hr <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
D_di <- list(TOTAL = NULL, CP111 = imp17)
k <- k_bai_wang
stopifnot(lag_nw(216) == 4, lag_nw(36) == 3, lag_nw(252) == 4)

prev_cv <- as.data.table(readRDS(file.path(path_output, "fase2_cv", "previsioni_cv.rds")))[metodo == "BaiWang_pre"]

sink(file.path(out_dir, "controlli_14_bai_wang.txt"), split = TRUE)
cat("=== Controlli di 14_bai_wang.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- 0. Controllo con la data finta: fine del pre a dicembre 2019 ---------------------------
# Dati trattati come all'origine 61 della CV (vedi 13_diagnostica_rho.R); stesse
# funzioni pca_bw, regime, controfattuale della stima vera.
o_cv <- which(date == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
grezza <- leggi("controlli_divisioni", "controlli_divisioni_inflazione_grezza.rds")
stopifnot(identical(names(grezza), names(ctrl$nostd)), identical(as.Date(grezza$time), date))
mese <- as.integer(format(date, "%m"))
destag_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  for (mm in 1:12) {
    sel <- mese[1:e] == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
Xc <- destag_ctrl(as.matrix(grezza[, -1]), e_cv)
hr_g <- leggi("croazia", "hr_inflazione_grezza.rds")
hr_g <- hr_g[as.Date(time) <= as.Date("2019-12-01")]      # solo fino alla fine del pre fittizia
stopifnot(nrow(hr_g) == o_cv)
anno_g <- as.integer(format(as.Date(hr_g$time), "%Y"))
mese_g <- as.integer(format(as.Date(hr_g$time), "%m"))
hr_destag_cv <- function(s) {
  y <- hr_g[[paste0("HR_", s)]]
  est <- if (s == "CP111") imp17[1:o_cv, 1] == 0 else rep(TRUE, length(y))
  blocco <- ifelse(anno_g <= 2012, 1L, 2L)
  out <- y
  for (b in 1:2) for (m in 1:12) {
    sel <- blocco == b & mese_g == m
    out[sel] <- y[sel] - mean(y[sel & est])
  }
  out
}
cat("0. Data finta (fine del pre a dicembre 2019 = origine 61 della CV): Bai e Wang pre\n")
c0 <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(c("std", "nostd"), function(v) {
  pc <- pca_bw(scale(Xc, center = TRUE, scale = v == "std"), k)
  y  <- c(hr_destag_cv(s), rep(NA_real_, cv_horizon))    # nessun dato croato dopo l'origine
  D  <- if (s == "CP111") imp17[1:e_cv, , drop = FALSE] else NULL
  r0 <- regime(pc$F, y, 1:o_cv, D)
  tf <- (o_cv + 1):e_cv
  cf <- controfattuale(pc$F, r0, tf)
  cv <- prev_cv[serie == s & versione == v & data_origine == as.Date("2019-12-01")][order(h)]
  stopifnot(nrow(cv) == cv_horizon, identical(as.Date(cv$mese), date[tf]))
  # a(0), lambda(0) della CV: le sue 36 previsioni sono esattamente lineari in (1, f_t)
  bcv <- ols(cbind(1, pc$F[tf, , drop = FALSE]), cv$previsto)
  data.table(serie = s, versione = v, diff_controfattuale = max(abs(cf - cv$previsto)),
             diff_coefficienti = max(abs(r0$b - bcv$b)), residuo_cv = max(abs(bcv$u)))
}))))
print(c0, row.names = FALSE, digits = 3)
ok0 <- all(c0$diff_controfattuale < 1e-10) && all(c0$diff_coefficienti < 1e-10) && all(c0$residuo_cv < 1e-10)
cat("   esito:", if (ok0) "OK (coincide con la CV)" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!ok0) { sink(); stop("Controllo con la data finta non superato: nessuna stima.") }

# --- 1-9. Stime su TOTAL, std e nostd ----------------------------------------------------------
pca <- lapply(Z, pca_bw, k = k)
stima <- lapply(c(std = "std", nostd = "nostd"), function(v) bai_wang(pca[[v]], y_hr$TOTAL, pre, post))

cat("1. Proprieta' esatte dell'effetto medio (TOTAL)\n")
c1 <- rbindlist(lapply(names(stima), function(v) data.table(
  versione = v, i_media_osservato_meno_controfattuale = stima[[v]]$medio$chk_i,
  ii_lrv_residui_post = stima[[v]]$medio$chk_ii)))
print(c1, row.names = FALSE, digits = 3)
ok1 <- all(c1[, -1] < 1e-10)
cat("   esito:", if (ok1) "OK" else "NON SUPERATO", "\n\n")

cat("2. Lag HAC: pre", lag_nw(length(pre)), "- post", lag_nw(length(post)),
    "- intero campione", lag_nw(length(pre) + length(post)), "(attesi 4, 3, 4)\n\n")

cat("3. Scomposizione: tau* = parte dalla costante + parte dai caricamenti\n")
d3 <- max(sapply(stima, function(s) s$mensile[, max(abs(tau_star - parte_costante - parte_caricamenti))]))
cat("   differenza massima:", format(d3, digits = 3), "\n\n")
ok3 <- d3 < 1e-12

cat("4. Var(f_t): Q dai caricamenti stimati; con F'F/T = I, Q = diag(autovalori)/N\n")
d4 <- max(sapply(names(pca), function(v) {
  Lm <- pca[[v]]$L
  Q  <- crossprod(Lm) / nrow(Lm)
  max(abs(Q - diag(diag(Q))))
}))
cat("   fuori diagonale massimo di Q:", format(d4, digits = 3), "\n\n")

# --- Test all'impatto (solo std, TOTAL e CP111) ----------------------------------------------
rmse_cv <- fread(file.path(path_output, "fase2_cv", "rmse_cv.csv"))[metodo == "BaiWang_pre" & versione == "std" & h == 1]
impatto <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) {
  r0 <- regime(pca$std$F, y_hr[[s]], pre, D_di[[s]])
  t1 <- post[1]
  y0 <- controfattuale(pca$std$F, r0, t1)
  eff <- y_hr[[s]][t1] - y0
  e <- prev_cv[serie == s & versione == "std" & h == 1]
  if (s == "CP111") e <- e[mese != as.Date("2017-01-01")]     # senza la finestra con gennaio 2017
  e <- e[, vero - previsto]
  rmse <- sqrt(mean(e^2))
  stopifnot(length(e) == if (s == "TOTAL") 61 else 60,
            abs(rmse - rmse_cv[serie == s, rmse]) < 1e-5)
  data.table(serie = s, osservato = y_hr[[s]][t1], controfattuale = y0, effetto = eff,
             rmse_cv_h1 = rmse, n_errori_cv = length(e), soglia = z95 * rmse, t = eff / rmse,
             p_empirico = (1 + sum(abs(e) >= abs(eff))) / (length(e) + 1))
}))

# --- Robustezza: k = 1, solo stime puntuali ---------------------------------------------
k1 <- rbindlist(lapply(c("std", "nostd"), function(v) {
  s1 <- bai_wang(pca_bw(Z[[v]], 1), y_hr$TOTAL, pre, post)
  data.table(versione = v, effetto_medio = s1$medio$stima, diff_costante = s1$diff_a$stima)
}))

# --- Salvataggio ----------------------------------------------------------------------------
mensile <- rbindlist(lapply(names(stima), function(v)
  data.table(serie = "TOTAL", versione = v, k = k, mese = date[stima[[v]]$mensile$t],
             stima[[v]]$mensile[, -"t"])))
num <- setdiff(names(mensile), c("serie", "versione", "k", "mese"))
fwrite(copy(mensile)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "bai_wang_mensile.csv"))

coef <- rbindlist(lapply(names(stima), function(v) rbindlist(lapply(0:1, function(d) {
  r <- stima[[v]][[paste0("r", d)]]
  data.table(serie = "TOTAL", versione = v, regime = c("pre", "post")[d + 1], mesi = r$n, lag_hac = r$L,
             coefficiente = c("a", paste0("lambda_", seq_len(k))), stima = r$b, se_hac = sqrt(diag(r$V)))
}))))
fwrite(copy(coef)[, `:=`(stima = round(stima, 6), se_hac = round(se_hac, 6))],
       file.path(out_dir, "bai_wang_coefficienti.csv"))

riga <- function(versione, quantita, stima, se = NA_real_, statistica = NA_real_, p = NA_real_,
                 serie = "TOTAL", nota = "") {
  data.table(serie = serie, versione = versione, quantita = quantita, stima = stima, se = se,
             ic_inf = stima - z95 * se, ic_sup = stima + z95 * se, statistica = statistica,
             p_value = p, nota = nota)
}
sintesi <- rbindlist(c(
  lapply(names(stima), function(v) {
    s <- stima[[v]]; m <- s$medio
    se_m <- sqrt(m$v_reg + m$v_f)
    rbind(
      riga(v, "effetto_medio_36_mesi", m$stima, se_m, m$stima / se_m, 2 * pnorm(-abs(m$stima / se_m)),
           nota = sprintf("var_reg = %.6g; var_f = %.6g", m$v_reg, m$v_f)),
      riga(v, "diff_costante_a1_meno_a0", s$diff_a$stima, s$diff_a$se, s$diff_a$stima / s$diff_a$se,
           2 * pnorm(-abs(s$diff_a$stima / s$diff_a$se)), nota = "test t"),
      riga(v, "chow_F_gen2023", NA_real_, statistica = s$chow$F, p = s$chow$p,
           nota = sprintf("F classico, df = (%d, %d)", s$chow$df1, s$chow$df2)),
      riga(v, "sola_costante_dummy_post", s$sola_costante$stima, s$sola_costante$se,
           s$sola_costante$stima / s$sola_costante$se,
           2 * pnorm(-abs(s$sola_costante$stima / s$sola_costante$se)),
           nota = sprintf("regressione unica, %d mesi, HAC L = %d", s$sola_costante$n, s$sola_costante$L)))
  }),
  lapply(seq_len(nrow(impatto)), function(i) with(impatto[i], riga(
    "std", "impatto_gen2023", effetto, statistica = t, p = p_empirico, serie = serie,
    nota = sprintf("osservato %.4f; controfattuale %.4f; RMSE CV h=1 %.4f (%d errori); soglia %.4f; p empirico",
                   osservato, controfattuale, rmse_cv_h1, n_errori_cv, soglia)))),
  lapply(seq_len(nrow(k1)), function(i) with(k1[i], rbind(
    riga(versione, "k1_effetto_medio_36_mesi", effetto_medio, nota = "robustezza k = 1, solo stima puntuale"),
    riga(versione, "k1_diff_costante_a1_meno_a0", diff_costante, nota = "robustezza k = 1, solo stima puntuale"))))))
num <- c("stima", "se", "ic_inf", "ic_sup", "statistica", "p_value")
fwrite(copy(sintesi)[, (num) := lapply(.SD, round, 6), .SDcols = num],
       file.path(out_dir, "bai_wang_sintesi.csv"))

cat("Sintesi: 0 =", ok0, "| 1 =", ok1, "| 3 =", ok3, "\n")
sink()
stopifnot(ok1, ok3)
cat("\nScritti bai_wang_mensile.csv, bai_wang_sintesi.csv, bai_wang_coefficienti.csv in", out_dir, "\n")
