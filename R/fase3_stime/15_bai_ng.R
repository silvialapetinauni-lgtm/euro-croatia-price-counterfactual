# =====================================================================
# 15_bai_ng.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.3: imputazione fattoriale di Bai e Ng (2021), algoritmo
# tall-wide alle divisioni, k = 2 (memorandum v2.15, Sez. 9.4, 9.5, 9.9;
# scelte in docs/scelte_cv.md, sezioni 1, 2 e 7; regola rho_2 >= 0,71
# superata nello step 3.0, docs/fase3_stime/diagnostica_rho.md).
#
#   Pannello: controlli delle divisioni (325 serie, file destag) + serie croata.
#   Blocco tall: solo i controlli, gen 2005 - dic 2025 (252 mesi).
#   Blocco wide: controlli + Croazia, solo pre gen 2005 - dic 2022 (216 mesi).
#   Tre scelte della CV (stessa funzione bai_ng di R/fase2_cv/07_cv_previsioni.R):
#     1. Croazia trattata come i controlli nella PCA wide (std: standardizzata
#        con media e sd del pre; nostd: solo centrata), poi in punti percentuali;
#     2. gennaio 2017 di CP111 come cella mancante (fuori dal wide, riempito
#        nella ristima);
#     3. costante che rende nulla la media del residuo croato nel pre.
#   Versione principale: tall-wide con ristima (una sola iterazione); accanto
#   il tall-wide semplice (scelte_cv.md, sezione 7.1).
#
#   TOTAL, std (principale) e nostd (confronto):
#     theta_t = osservato - controfattuale, mese per mese, nei 36 mesi post;
#     effetto medio sui 36 mesi con IC al 95% e p-value (normale), varianza
#     della sezione 7.2 di scelte_cv.md:
#       V = (1/T0) cbar' Q^-1 Phi Q^-1 cbar + (1/T1) Omega_eps
#       c_t = (1, F_t')' nella base del controfattuale di ciascuna versione,
#       Q = (1/T0) sum_pre c_t c_t', Phi = Newey-West di c_t eps_t sul pre,
#       Omega_eps = varianza di lungo periodo HAC dei residui croati del pre;
#       Bartlett, L = floor(4 (T0/100)^(2/9)) = 4, senza correzione per i gdl.
#   Gennaio 2023 (TOTAL e CP111): solo confronto descrittivo, nessun test.
#   NON si calcola l'effetto cumulato. Niente intervalli mese per mese.
#   Rotazione: rho_1, rho_2 e R^2 per fattore, ricalcolati e confrontati con
#   output/fase3_stime/diagnostica_rho.csv (step 3.0).
#   Robustezze in appendice (solo stime puntuali, segno e ordine di grandezza):
#     gruppi con k = 3 (tall-wide e ristima); variante a proiezione ai gruppi
#     con k = 14 (deve coincidere con la PCR).
#
# Controlli PRIMA delle stime (se uno fallisce lo script si ferma):
#   A. data finta: con fine del pre a dicembre 2019 e i dati trattati come
#      all'origine 61 della CV, la funzione ritrova le previsioni BaiNg_tw e
#      BaiNg_ristima della CV (e la variante a proiezione ai gruppi, k = 14,
#      ritrova la PCR della CV);
#   B. dati croati dopo dicembre 2022 sostituiti da numeri casuali: il
#      controfattuale (e la varianza) non cambiano;
#   C. variante a proiezione (divisioni, k = 2) = controfattuale pre di Bai e
#      Wang dello step 3.1 (output/fase3_stime/bai_wang_mensile.csv e
#      ricalcolo esatto con OLS).
#
# Input:  data/processed/controlli_{divisioni,gruppi}/controlli_*_destag_{std,nostd}.rds
#         data/processed/croazia/hr_destag_2blocchi.rds
#         data/processed/supporto/calendario.rds
#         output/fase2_cv/previsioni_cv.rds
#         output/fase3_stime/diagnostica_rho.csv, bai_wang_mensile.csv, bai_wang_sintesi.csv
#         per il controllo A: *_inflazione_grezza.rds
# Output: output/fase3_stime/bai_ng_mensile.csv    (theta_t, TOTAL)
#         output/fase3_stime/bai_ng_sintesi.csv    (effetto medio, gen 2023, robustezze)
#         output/fase3_stime/bai_ng_rotazione.csv  (rho_1, rho_2, R^2)
#         output/fase3_stime/controlli_15_bai_ng.txt
# Da eseguire dalla cartella principale del progetto. Tempo: meno di un minuto.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase3_stime")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
z95 <- qnorm(0.975)
tol <- 1e-10

# --- Funzioni -------------------------------------------------------------------
lag_nw <- function(n) floor(4 * (n / 100)^(2 / 9))

# Newey-West (Bartlett) di g_t (righe di g), media di lungo periodo / n:
#   Gamma_0 + sum_l (1 - l/(L+1)) (Gamma_l + Gamma_l'), Gamma_l = (1/n) sum_t g_t g_{t-l}'
lrv_mat <- function(g, L) {
  g <- as.matrix(g)
  n <- nrow(g)
  S <- crossprod(g) / n
  for (l in seq_len(L)) {
    G <- crossprod(g[-(1:l), , drop = FALSE], g[1:(n - l), , drop = FALSE]) / n
    S <- S + (1 - l / (L + 1)) * (G + t(G))
  }
  S
}

pca_fl <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
}

# PCA del blocco tall nel formato della CV (Z, u, d, v)
pca_tall <- function(Z, k) {
  sv <- svd(Z, nu = k, nv = k)
  list(Z = Z, u = sv$u, d = sv$d[1:k], v = sv$v)
}

# Bai e Ng tall-wide: stessi passi della funzione bai_ng di
# R/fase2_cv/07_cv_previsioni.R, con k come argomento, y su tutti i mesi
# (si usano SOLO i mesi 1..o) e in piu' la base (1, F_t) e i coefficienti di
# ciascun controfattuale in punti percentuali, per la varianza.
#   p: PCA del blocco tall (mesi 1..e); y: serie croata destagionalizzata;
#   o: ultimo mese del pre; tf: mesi da prevedere; salta: celle croate
#   mancanti nel pre (CP111: gennaio 2017); D: impulso (solo per la proiezione)
bai_ng <- function(p, y, o, tf, standardizza, k, salta = integer(0), D = NULL) {
  y  <- y[seq_len(o)]                                            # nessun dato croato dopo o
  e  <- nrow(p$Z)
  N  <- ncol(p$Z)
  Ft <- p$u[, 1:k, drop = FALSE] * sqrt(e)                       # 1. fattori tall
  Lt <- p$v[, 1:k, drop = FALSE] %*% diag(p$d[1:k], k) / sqrt(e)
  oss <- setdiff(seq_len(o), salta)
  mu  <- mean(y[oss])
  sc  <- if (standardizza) sd(y[oss]) else 1
  yc  <- (y - mu) / sc

  w   <- pca_fl(cbind(p$Z[oss, , drop = FALSE], yc[oss]), k)     # 2. blocco wide
  Lw  <- w$L[1:N, , drop = FALSE]
  B   <- solve(crossprod(Lw), crossprod(Lw, Lt))                 # 3. Lt ~ Lw B
  l_tw <- drop(t(B) %*% w$L[N + 1, ])                            # caricamento croato nella base tall
  comune <- drop(Ft %*% l_tw)
  a   <- mean(yc[oss] - comune[oss])
  tw  <- mu + sc * (a + comune[tf])                              # 4. controfattuale

  y_pieno <- c(yc, a + comune[(o + 1):e])                        # 5. ristima, una iterazione
  y_pieno[salta] <- a + comune[salta]
  f  <- pca_fl(cbind(p$Z, y_pieno - mean(y_pieno)), k)
  comune2 <- drop(f$F %*% f$L[N + 1, ])
  a2 <- mean(yc[oss] - comune2[oss])
  ristima <- mu + sc * (a2 + comune2[tf])

  X  <- cbind(1, Ft, D)                                          # variante a proiezione
  b  <- lm.fit(X[seq_len(o), , drop = FALSE], y)$coefficients
  b[is.na(b)] <- 0
  proiezione <- drop(cbind(1, Ft[tf, , drop = FALSE]) %*% b[1:(k + 1)])

  r2 <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
  cc <- cancor(Ft[oss, , drop = FALSE], w$F)$cor
  list(tw = tw, ristima = ristima, proiezione = proiezione, oss = oss,
       # base e coefficienti in punti percentuali: y(0)_t = c_t' coef
       base = list(tw = cbind(1, Ft), ristima = cbind(1, f$F)),
       coef = list(tw = c(mu + sc * a, sc * l_tw), ristima = c(mu + sc * a2, sc * f$L[N + 1, ])),
       diag = c(rho1 = cc[1], rho2 = cc[2], setNames(r2, paste0("r2_f", seq_len(k)))))
}

# Effetto medio e varianza (scelte_cv.md, sezione 7.2) per una versione
effetto_medio <- function(C, coef, y, oss, post) {
  y0  <- drop(C %*% coef)
  eps <- y[oss] - y0[oss]                                        # residui croati del pre
  Cp  <- C[oss, , drop = FALSE]
  T0  <- length(oss); T1 <- length(post)
  L   <- lag_nw(T0)
  Q   <- crossprod(Cp) / T0
  Phi <- lrv_mat(Cp * eps, L)
  Om  <- drop(lrv_mat(eps, L))
  cb  <- colMeans(C[post, , drop = FALSE])
  Qi  <- solve(Q)
  v_car <- drop(t(cb) %*% Qi %*% Phi %*% Qi %*% cb) / T0
  v_rum <- Om / T1
  theta <- y[post] - y0[post]
  st <- mean(theta); se <- sqrt(v_car + v_rum)
  list(theta = theta, y0 = y0[post], stima = st, se = se, v_caricamento = v_car, v_rumore = v_rum,
       omega = Om, sigma2 = mean(eps^2), media_eps = mean(eps), L = L, T0 = T0, T1 = T1,
       z = st / se, p = 2 * pnorm(-abs(st / se)))
}

# --- Dati -------------------------------------------------------------------------
leggi_ctrl <- function(pannello) {
  d <- list(std   = leggi(paste0("controlli_", pannello), paste0("controlli_", pannello, "_destag_std.rds")),
            nostd = leggi(paste0("controlli_", pannello), paste0("controlli_", pannello, "_destag_nostd.rds")))
  stopifnot(identical(as.Date(d$std$time), as.Date(d$nostd$time)), identical(names(d$std), names(d$nostd)))
  X <- as.matrix(d$nostd[, -1])
  Z <- list(std = scale(X), nostd = scale(X, scale = FALSE))
  stopifnot(max(abs(Z$std - as.matrix(d$std[, -1]))) < 1e-10)
  list(date = as.Date(d$nostd$time), Z = Z)
}
div <- leggi_ctrl("divisioni")
grp <- leggi_ctrl("gruppi")
date <- div$date
hr   <- leggi("croazia", "hr_destag_2blocchi.rds")
cal  <- leggi("supporto", "calendario.rds")
stopifnot(identical(grp$date, date), identical(as.Date(hr$time), date), identical(as.Date(cal$time), date),
          date[1] == sample_start, max(date) == sample_end, ncol(div$Z$std) == 325,
          ncol(grp$Z$std) == 1113, !anyNA(hr))

T0 <- sum(date <= last_pre)
pre  <- seq_len(T0)
post <- which(date >= treatment_date & date <= sample_end)
stopifnot(T0 == 216, length(post) == 36, date[post[1]] == as.Date("2023-01-01"), lag_nw(216) == 4)
imp17 <- cbind(imp17 = as.numeric(cal$impulso_CP111_2017 == 1))
mese_iva <- which(imp17[, 1] == 1)
stopifnot(length(mese_iva) == 1, date[mese_iva] == as.Date("2017-01-01"))
y_hr  <- list(TOTAL = hr$HR_TOTAL, CP111 = hr$HR_CP111)
salta <- list(TOTAL = integer(0), CP111 = mese_iva)
D_di  <- list(TOTAL = NULL, CP111 = imp17)
k  <- k_bai_wang
versioni <- c(std = "std", nostd = "nostd")

prev_cv <- as.data.table(readRDS(file.path(path_output, "fase2_cv", "previsioni_cv.rds")))
prev_cv <- prev_cv[data_origine == as.Date("2019-12-01") &
                   (metodo %in% c("BaiNg_tw", "BaiNg_ristima") | (metodo == "PCR" & k == 14))]

sink(file.path(out_dir, "controlli_15_bai_ng.txt"), split = TRUE)
cat("=== Controlli di 15_bai_ng.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")
ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }

# --- A. Data finta: fine del pre a dicembre 2019 (= origine 61 della CV) -----------------
# Dati come all'origine 61: controlli destagionalizzati (12 medie) e standardizzati
# su 2005-2022, PCA su quei 216 mesi; Croazia a due blocchi con medie fino a
# dicembre 2019 (CP111 senza gennaio 2017), troncata a dicembre 2019.
o_cv <- which(date == as.Date("2019-12-01"))
e_cv <- o_cv + cv_horizon
tf_cv <- (o_cv + 1):e_cv
mese <- as.integer(format(date, "%m"))
destag_ctrl <- function(X, e) {
  X <- X[1:e, , drop = FALSE]
  for (mm in 1:12) {
    sel <- mese[1:e] == mm
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
  }
  X
}
grezza <- list(divisioni = leggi("controlli_divisioni", "controlli_divisioni_inflazione_grezza.rds"),
               gruppi    = leggi("controlli_gruppi", "controlli_gruppi_inflazione_grezza.rds"))
for (g in grezza) stopifnot(identical(as.Date(g$time), date))
Xc <- lapply(grezza, function(g) destag_ctrl(as.matrix(g[, -1]), e_cv))
hr_g <- leggi("croazia", "hr_inflazione_grezza.rds")
hr_g <- hr_g[as.Date(time) <= as.Date("2019-12-01")]       # solo fino alla fine del pre fittizia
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
cat("A. Data finta (fine del pre a dicembre 2019 = origine 61 della CV)\n")
cA <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versioni, function(v) {
  st <- v == "std"
  y  <- c(hr_destag_cv(s), rep(NA_real_, cv_horizon))     # nessun dato croato dopo l'origine
  sl <- if (s == "CP111") mese_iva else integer(0)
  D  <- if (s == "CP111") imp17[1:e_cv, , drop = FALSE] else NULL
  bn <- bai_ng(pca_tall(scale(Xc$divisioni, scale = st), k), y, o_cv, tf_cv, st, k, sl, D)
  pg <- bai_ng(pca_tall(scale(Xc$gruppi, scale = st), 14), y, o_cv, tf_cv, st, 14, sl, D)
  cv <- function(m) {
    r <- prev_cv[serie == s & versione == v & metodo == m][order(h)]
    stopifnot(nrow(r) == cv_horizon, identical(as.Date(r$mese), date[tf_cv]))
    r$previsto
  }
  data.table(serie = s, versione = v,
             diff_tw = max(abs(bn$tw - cv("BaiNg_tw"))),
             diff_ristima = max(abs(bn$ristima - cv("BaiNg_ristima"))),
             diff_proiezione_gruppi14_pcr = max(abs(pg$proiezione - cv("PCR"))))
}))))
print(cA, row.names = FALSE, digits = 3)
# le previsioni della CV sono salvate in doppia precisione (rds)
okA <- all(as.matrix(cA[, -(1:2)]) < tol)
cat("   esito:", if (okA) "OK (coincide con la CV)" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okA) ferma("Controllo A (data finta) non superato: nessuna stima.")

# --- Stime vere (divisioni, k = 2) ------------------------------------------------------
pt_div <- lapply(div$Z, pca_tall, k = k)
stima_bn <- function(s, v, y = y_hr[[s]], pt = pt_div[[v]], kk = k)
  bai_ng(pt, y, T0, post, v == "std", kk, salta[[s]], D_di[[s]])
bn <- lapply(c(TOTAL = "TOTAL", CP111 = "CP111"), function(s) lapply(versioni, function(v) stima_bn(s, v)))

# --- B. Dati croati dopo dicembre 2022 sostituiti da numeri casuali ----------------------
cat("B. Dati croati dopo dicembre 2022 sostituiti da numeri casuali\n")
set.seed(20261106)
cB <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versioni, function(v) {
  y_r <- y_hr[[s]]
  y_r[post] <- rnorm(length(post), 0, 10)
  b0 <- bn[[s]][[v]]; b1 <- stima_bn(s, v, y = y_r)
  # la varianza dipende solo dal pre: si confrontano anche i suoi termini
  m0 <- effetto_medio(b0$base$ristima, b0$coef$ristima, y_hr[[s]], b0$oss, post)
  m1 <- effetto_medio(b1$base$ristima, b1$coef$ristima, y_r, b1$oss, post)
  data.table(serie = s, versione = v,
             diff_tw = max(abs(b0$tw - b1$tw)), diff_ristima = max(abs(b0$ristima - b1$ristima)),
             diff_proiezione = max(abs(b0$proiezione - b1$proiezione)),
             diff_varianza = abs(m0$se^2 - m1$se^2))
}))))
print(cB, row.names = FALSE, digits = 3)
okB <- all(as.matrix(cB[, -(1:2)]) < tol)
cat("   esito:", if (okB) "OK (il controfattuale non cambia)" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okB) ferma("Controllo B (post casuale) non superato: nessuna stima.")

# --- C. Proiezione (divisioni, k = 2) = Bai e Wang pre dello step 3.1 -----------------------
cat("C. Variante a proiezione (divisioni, k = 2) = controfattuale pre di Bai e Wang (step 3.1)\n")
bw_m <- fread(file.path(path_output, "fase3_stime", "bai_wang_mensile.csv"))
cC <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versioni, function(v) {
  F <- pt_div[[v]]$u * sqrt(nrow(pt_div[[v]]$Z))
  X <- cbind(1, F, D_di[[s]])
  b <- solve(crossprod(X[pre, ]), crossprod(X[pre, ], y_hr[[s]][pre]))
  bw <- drop(cbind(1, F[post, ]) %*% b[1:(k + 1)])
  csv <- if (s == "TOTAL") max(abs(bn[[s]][[v]]$proiezione -
                                   bw_m[versione == v][order(mese)]$controfattuale_pre)) else NA_real_
  data.table(serie = s, versione = v, diff_ols_esatto = max(abs(bn[[s]][[v]]$proiezione - bw)),
             diff_csv_step31 = csv)
}))))
# per CP111 lo step 3.1 salva solo gennaio 2023 (bai_wang_sintesi.csv, 4 decimali)
bw_s <- fread(file.path(path_output, "fase3_stime", "bai_wang_sintesi.csv"))
cf_cp111 <- as.numeric(sub(".*controfattuale ([-0-9.]+);.*", "\\1",
                           bw_s[serie == "CP111" & quantita == "impatto_gen2023", nota]))
d_cp111 <- abs(bn$CP111$std$proiezione[1] - cf_cp111)
print(cC, row.names = FALSE, digits = 3)
cat("   CP111 std, gennaio 2023, contro bai_wang_sintesi.csv (4 decimali):", format(d_cp111, digits = 3), "\n")
# il csv dello step 3.1 e' arrotondato a 6 decimali
okC <- all(cC$diff_ols_esatto < tol) && all(cC$diff_csv_step31 < 1e-6, na.rm = TRUE) && d_cp111 < 5e-5
cat("   esito:", if (okC) "OK" else "NON SUPERATO: lo script si ferma", "\n\n")
if (!okC) ferma("Controllo C (proiezione = Bai e Wang) non superato: nessuna stima.")

# --- D. Coerenza interna: base e coefficienti riproducono i controfattuali ------------------
cD <- max(sapply(bn, function(x) sapply(x, function(b) max(
  abs(drop(b$base$tw[post, ] %*% b$coef$tw) - b$tw),
  abs(drop(b$base$ristima[post, ] %*% b$coef$ristima) - b$ristima)))))
cat("D. y(0) = c_t' coef nella base di ciascuna versione: differenza massima", format(cD, digits = 3), "\n")
okD <- cD < tol

# --- E. Rotazione: rho_1, rho_2, R^2 contro lo step 3.0 ---------------------------------
rho30 <- fread(file.path(path_output, "fase3_stime", "diagnostica_rho.csv"))[grepl("^fase3", campione)]
rot <- rbindlist(lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versioni, function(v)
  data.table(pannello = "divisioni", k = k, serie = s, versione = v, t(bn[[s]][[v]]$diag))))))
cE <- merge(rot, rho30[, .(serie, versione, s_rho1 = rho1, s_rho2 = rho2, s_r2_f1 = r2_f1, s_r2_f2 = r2_f2)],
            by = c("serie", "versione"))
dE <- cE[, max(abs(c(rho1 - s_rho1, rho2 - s_rho2, r2_f1 - s_r2_f1, r2_f2 - s_r2_f2)))]
cat("E. rho_1, rho_2, R^2 contro diagnostica_rho.csv (4 decimali): differenza massima",
    format(dE, digits = 3), "\n")
okE <- nrow(cE) == 4 && dE < 5e-5

# --- F. Termine del caricamento = sandwich HAC su (1, F_t) nel pre ---------------------------
mT <- lapply(versioni, function(v) {
  b <- bn$TOTAL[[v]]
  lapply(c(ristima = "ristima", tw = "tw"), function(m)
    effetto_medio(b$base[[m]], b$coef[[m]], y_hr$TOTAL, b$oss, post))
})
cF <- max(sapply(versioni, function(v) sapply(c("ristima", "tw"), function(m) {
  b <- bn$TOTAL[[v]]; C <- b$base[[m]]; Cp <- C[b$oss, ]
  eps <- y_hr$TOTAL[b$oss] - drop(Cp %*% b$coef[[m]])
  B <- solve(crossprod(Cp)); S <- lrv_mat(Cp * eps, 4) * nrow(Cp)
  cb <- colMeans(C[post, ])
  abs(drop(t(cb) %*% B %*% S %*% B %*% cb) - mT[[v]][[m]]$v_caricamento)
})))
cat("F. (1/T0) cbar' Q^-1 Phi Q^-1 cbar = cbar' (C'C)^-1 S (C'C)^-1 cbar: differenza", format(cF, digits = 3), "\n")
cat("   media dei residui croati del pre (scelta 3):",
    format(max(abs(unlist(lapply(mT, lapply, `[[`, "media_eps")))), digits = 3), "\n")
okF <- cF < 1e-14 && max(abs(unlist(lapply(mT, lapply, `[[`, "media_eps")))) < tol

# --- Robustezze in appendice: gruppi ------------------------------------------------------
pt_g3  <- lapply(grp$Z, pca_tall, k = 3)
pt_g14 <- lapply(grp$Z, pca_tall, k = 14)
rob <- rbindlist(lapply(versioni, function(v) {
  g3  <- stima_bn("TOTAL", v, pt = pt_g3[[v]], kk = 3)
  g14 <- stima_bn("TOTAL", v, pt = pt_g14[[v]], kk = 14)
  F <- pt_g14[[v]]$u * sqrt(nrow(pt_g14[[v]]$Z))
  X <- cbind(1, F)
  pcr <- drop(X[post, ] %*% solve(crossprod(X[pre, ]), crossprod(X[pre, ], y_hr$TOTAL[pre])))
  rbind(
    data.table(versione = v, quantita = "gruppi_k3_effetto_medio_ristima", stima = mean(y_hr$TOTAL[post] - g3$ristima)),
    data.table(versione = v, quantita = "gruppi_k3_effetto_medio_tw", stima = mean(y_hr$TOTAL[post] - g3$tw)),
    data.table(versione = v, quantita = "gruppi_k14_effetto_medio_proiezione", stima = mean(y_hr$TOTAL[post] - g14$proiezione)),
    data.table(versione = v, quantita = "gruppi_k14_effetto_medio_pcr", stima = mean(y_hr$TOTAL[post] - pcr)),
    data.table(versione = v, quantita = "gruppi_k14_diff_max_proiezione_pcr", stima = max(abs(g14$proiezione - pcr))),
    data.table(versione = v, quantita = paste0("gruppi_k3_", names(g3$diag)), stima = unname(g3$diag)))
}))
dG <- max(rob[grepl("diff_max", quantita), stima])
cat("G. Proiezione ai gruppi (k = 14) = PCR (OLS su 1 e 14 fattori, pre): differenza massima",
    format(dG, digits = 3), "\n\n")
okG <- dG < tol

cat("Sintesi: A =", okA, "| B =", okB, "| C =", okC, "| D =", okD, "| E =", okE, "| F =", okF, "| G =", okG, "\n")
sink()
stopifnot(okD, okE, okF, okG)

# --- Salvataggio ------------------------------------------------------------------------
metodi <- c(ristima = "ristima", tw = "tw")
mensile <- rbindlist(lapply(versioni, function(v) rbindlist(lapply(metodi, function(m)
  data.table(serie = "TOTAL", versione = v, metodo = m, mese = date[post], osservato = y_hr$TOTAL[post],
             controfattuale = mT[[v]][[m]]$y0, theta = mT[[v]][[m]]$theta)))))
num <- c("osservato", "controfattuale", "theta")
fwrite(copy(mensile)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_ng_mensile.csv"))

riga <- function(serie, versione, metodo, quantita, stima, se = NA_real_, statistica = NA_real_,
                 p = NA_real_, nota = "")
  data.table(serie = serie, versione = versione, metodo = metodo, quantita = quantita, stima = stima,
             se = se, ic_inf = stima - z95 * se, ic_sup = stima + z95 * se, statistica = statistica,
             p_value = p, nota = nota)
sintesi <- rbindlist(c(
  lapply(versioni, function(v) rbindlist(lapply(metodi, function(m) {
    r <- mT[[v]][[m]]
    rbind(riga("TOTAL", v, m, "effetto_medio_36_mesi", r$stima, r$se, r$z, r$p,
               nota = sprintf("var_caricamento = %.6g; var_rumore = %.6g; Omega = %.6g; sigma2 pre = %.6g; L = %d; T0 = %d; T1 = %d",
                              r$v_caricamento, r$v_rumore, r$omega, r$sigma2, r$L, r$T0, r$T1)),
          riga("TOTAL", v, m, "var_caricamento", r$v_caricamento),
          riga("TOTAL", v, m, "var_rumore", r$v_rumore))
  }))),
  lapply(c("TOTAL", "CP111"), function(s) rbindlist(lapply(versioni, function(v) rbindlist(lapply(c(metodi, proiezione = "proiezione"), function(m) {
    b <- bn[[s]][[v]]; y0 <- b[[m]][1]
    riga(s, v, m, "gen2023_osservato_meno_controfattuale", y_hr[[s]][post[1]] - y0,
         nota = sprintf("descrittivo, nessun test; osservato %.4f; controfattuale %.4f", y_hr[[s]][post[1]], y0))
  }))))),
  list(rob[, riga("TOTAL", versione, "appendice", quantita, stima,
                  nota = "robustezza in appendice: solo stima puntuale")])))
num <- c("stima", "se", "ic_inf", "ic_sup", "statistica", "p_value")
fwrite(copy(sintesi)[, (num) := lapply(.SD, round, 6), .SDcols = num], file.path(out_dir, "bai_ng_sintesi.csv"))

rot_all <- rbind(rot, rbindlist(lapply(versioni, function(v)
  data.table(pannello = "gruppi", k = 3, serie = "TOTAL", versione = v,
             t(setNames(rob[versione == v & grepl("^gruppi_k3_(rho|r2)", quantita), stima],
                        sub("gruppi_k3_", "", rob[versione == v & grepl("^gruppi_k3_(rho|r2)", quantita), quantita])))))),
  fill = TRUE)
fwrite(rot_all[, lapply(.SD, function(x) if (is.numeric(x)) round(x, 4) else x)],
       file.path(out_dir, "bai_ng_rotazione.csv"))
cat("\nScritti bai_ng_mensile.csv, bai_ng_sintesi.csv, bai_ng_rotazione.csv in", out_dir, "\n")
