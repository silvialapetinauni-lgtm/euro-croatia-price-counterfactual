# =========================================================================
# 03_stime.R
# Fase 3 - Stime: Bai e Wang, Bai e Ng, benchmark OLS, FarmTreat, sintesi e figure
#
# Ogni passo e' una funzione (passo_XX_...) con, sopra, la descrizione di cosa
# fa, dei suoi input e dei suoi output. In fondo al file i passi vengono
# eseguiti in ordine. Da lanciare dalla cartella principale della consegna,
# dopo i file delle fasi precedenti:  Rscript 03_stime.R
# I percorsi citati nelle descrizioni (R/fase.../NN_nome.R) sono i nomi
# originali dei passi, ora funzioni di questo file.
# =========================================================================

source("00_setup.R")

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
passo_13_diagnostica_rho <- function() {
  library(data.table)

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
}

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
passo_14_bai_wang <- function() {
  library(data.table)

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
}

# =====================================================================
# 14b_paper_bai_wang.R
# Tabelle e figure della sezione del paper su Bai e Wang, dai csv del passo 14
# (nessuna stima): tabelle LaTeX dei risultati di TOTAL (versione
# standardizzata e non) e del test all'impatto; figure di tau*_t con IC al 95%
# e scomposizione in parte dalla costante e parte dai caricamenti.
#
# Input:  output/fase3_stime/bai_wang_{sintesi,mensile}.csv
# Output: output/fase3_stime/paper_bai_wang/
#           tab_totale_std.tex, tab_totale_nostd.tex, tab_impatto.tex,
#           fig_bw_tau_std.png, fig_bw_tau_nostd.png
# =====================================================================
passo_14b_paper_bai_wang <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase3_stime", "paper_bai_wang")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  s <- fread(file.path("output", "fase3_stime", "bai_wang_sintesi.csv"))
  m <- fread(file.path("output", "fase3_stime", "bai_wang_mensile.csv"))
  m[, mese := as.Date(mese)]
  stopifnot(nrow(m) == 72, nrow(s) == 14)

  # --- Formati ------------------------------------------------------------------------
  num <- function(x, d = 3) {
    out <- formatC(x, format = "f", digits = d)
    out <- sub("^-", "\\\\ensuremath{-}", out)
    ifelse(is.na(x), "--", out)
  }
  pval <- function(p) ifelse(p < 0.001, "\\ensuremath{<}0.001", num(p, 3))
  ci <- function(lo, hi) sprintf("[%s, %s]", num(lo), num(hi))
  riga <- function(...) paste(paste(..., sep = " & "), "\\\\")
  q <- function(v, nome, sr = "TOTAL") {
    r <- s[versione == v & quantita == nome & serie == sr]
    stopifnot(nrow(r) == 1)
    r
  }
  nota <- function(r, campo) as.numeric(sub(paste0(".*", campo, " ([-0-9.e]+).*"), "\\1", r$nota))

  # --- Tabella a): TOTAL, una per versione ----------------------------------------
  tab_totale <- function(v) {
    lab <- if (v == "std") "standardised" else "non-standardised"
    am <- q(v, "effetto_medio_36_mesi")
    da <- q(v, "diff_costante_a1_meno_a0")
    ch <- q(v, "chow_F_gen2023")
    sc <- q(v, "sola_costante_dummy_post")
    k1m <- q(v, "k1_effetto_medio_36_mesi")
    k1a <- q(v, "k1_diff_costante_a1_meno_a0")
    df <- as.integer(regmatches(ch$nota, gregexpr("[0-9]+", ch$nota))[[1]])
    c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
      "\\begin{tabular}{lccccc}", "\\toprule",
      riga("", "Estimate", "s.e.", "95\\% CI", "Statistic", "$p$-value"), "\\midrule",
      riga("Average effect over 36 months, $\\bar\\tau^*$", num(am$stima), num(am$se),
           ci(am$ic_inf, am$ic_sup), sprintf("$z = %s$", num(am$statistica, 2)), pval(am$p_value)),
      riga("Constant shift, $\\hat a(1) - \\hat a(0)$", num(da$stima), num(da$se),
           ci(da$ic_inf, da$ic_sup), sprintf("$t = %s$", num(da$statistica, 2)), pval(da$p_value)),
      riga(sprintf("Chow test, break in Jan.~2023, $F(%d, %d)$", df[1], df[2]), "--", "--", "--",
           sprintf("$F = %s$", num(ch$statistica, 2)), pval(ch$p_value)),
      riga("Constant-only version, post dummy", num(sc$stima), num(sc$se),
           ci(sc$ic_inf, sc$ic_sup), sprintf("$z = %s$", num(sc$statistica, 2)), pval(sc$p_value)),
      "\\midrule",
      riga("$k = 1$: average effect over 36 months", num(k1m$stima), "--", "--", "--", "--"),
      riga("$k = 1$: constant shift, $\\hat a(1) - \\hat a(0)$", num(k1a$stima), "--", "--", "--", "--"),
      "\\bottomrule", "\\end{tabular}",
      sprintf(paste0(
        "\\caption{Bai and Wang, \\texttt{TOTAL}, %s version: effects on monthly inflation ",
        "(percentage points per month), divisions panel, $k = 2$. Pre: Jan.~2005--Dec.~2022 (216 months); ",
        "post: Jan.~2023--Dec.~2025 (36 months). Standard errors: Newey--West (Bartlett) HAC, ",
        "$L = 4$ (pre), $3$ (post), $4$ (full sample, constant-only version); for $\\bar\\tau^*$ they include ",
        "the factor-estimation term. 95\\%% intervals and $p$-values from the normal distribution, except ",
        "the Chow test ($F$ distribution). Constant-only version: one regression over Jan.~2005--Dec.~2025 ",
        "of $y_t$ on $(1, \\hat f_t, \\mathbf{1}\\{t \\ge \\text{Jan.~2023}\\})$. ",
        "$k = 1$: robustness, point estimates only.}"), lab),
      sprintf("\\label{tab:bw-total-%s}", v), "\\end{table}")
  }

  # --- Tabella b): test all'impatto ----------------------------------------------------
  tab_impatto <- function() {
    righe <- vapply(c("TOTAL", "CP111"), function(sr) {
      r <- q("std", "impatto_gen2023", sr)
      n <- as.integer(sub(".*\\(([0-9]+) errori\\).*", "\\1", r$nota))
      riga(sprintf("\\texttt{%s}", sr), num(nota(r, "osservato")), num(nota(r, "controfattuale")),
           num(r$stima), sprintf("%s (%d)", num(nota(r, "RMSE CV h=1")), n), num(nota(r, "soglia")),
           num(r$statistica, 2), sprintf("%s $= %d/%d$", num(r$p_value, 3), round(r$p_value * (n + 1)), n + 1))
    }, character(1))
    c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
      "\\begin{tabular}{lccccccc}", "\\toprule",
      riga("Series", "Observed", "Counterfactual", "Effect", "RMSE$_{\\text{CV}}$ (errors)",
           "Threshold", "$t$", "Empirical $p$"), "\\midrule", righe,
      "\\bottomrule", "\\end{tabular}",
      paste0("\\caption{Impact test with Bai and Wang, January 2023, standardised version: robustness of ",
             "the main impact test, which uses FarmTreat. Counterfactual $\\hat a(0) + \\hat\\lambda(0)'\\hat f_t$ ",
             "(for \\texttt{CP111} the pre regression includes the January 2017 impulse); effect = observed ",
             "$-$ counterfactual, in percentage points. RMSE$_{\\text{CV}}$: root mean squared error at $h = 1$ of ",
             "the Phase~2 cross-validation of Bai and Wang (\\texttt{CP111} without the window containing ",
             "January 2017). Threshold $= 1.96 \\times \\text{RMSE}_{\\text{CV}}$; $t$ = effect / ",
             "RMSE$_{\\text{CV}}$; empirical $p = (1 + \\#\\{|e| \\ge |\\text{effect}|\\}) / (n + 1)$ over the ",
             "$n$ cross-validation errors.}"),
      "\\label{tab:bw-impact}", "\\end{table}")
  }

  writeLines(tab_totale("std"),   file.path(out_dir, "tab_totale_std.tex"))
  writeLines(tab_totale("nostd"), file.path(out_dir, "tab_totale_nostd.tex"))
  writeLines(tab_impatto(),       file.path(out_dir, "tab_impatto.tex"))

  # --- Figure: tau*_t con IC 95% (a) e scomposizione (b) -------------------------------
  col_tau <- "#2a78d6"; col_banda <- "#cde2fb"; col_cost <- "#eb6834"
  ink <- "#3d3d3a"; muted <- "#8a8984"; grid <- "#e6e5e0"
  figura <- function(v) {
    x <- m[versione == v][order(mese)]
    png(file.path(out_dir, sprintf("fig_bw_tau_%s.png", v)), width = 7, height = 6.2, units = "in",
        res = 200, pointsize = 10)
    par(mfrow = c(2, 1), mar = c(3, 4.2, 2.4, 1), mgp = c(2.6, 0.6, 0), tcl = -0.25,
        col.axis = ink, col.lab = ink, fg = muted, las = 1)
    tick <- seq(as.Date("2023-01-01"), as.Date("2025-10-01"), by = "3 months")
    asse_x <- function() axis(1, at = tick, labels = format(tick, "%b %Y"), cex.axis = 0.8)
    griglia <- function(yl) abline(h = pretty(yl), col = grid, lwd = 0.8)

    spazio <- function(yl) c(yl[1], yl[2] + 0.3 * diff(yl))   # spazio per la legenda in alto
    yl <- spazio(range(x$ic_inf, x$ic_sup, 0))
    plot(x$mese, x$tau_star, type = "n", ylim = yl, xaxt = "n", xlab = "",
         ylab = "pp per month", main = "", bty = "n")
    griglia(yl)
    polygon(c(x$mese, rev(x$mese)), c(x$ic_inf, rev(x$ic_sup)), col = col_banda, border = NA)
    abline(h = 0, col = muted, lwd = 1)
    lines(x$mese, x$tau_star, col = col_tau, lwd = 2)
    points(x$mese, x$tau_star, col = col_tau, pch = 16, cex = 0.7)
    asse_x()
    title(main = "(a) Systematic effect with 95% interval",
          adj = 0, font.main = 1, cex.main = 1, col.main = ink)
    legend("topleft", c("systematic effect", "95% interval"), col = c(col_tau, col_banda),
           lwd = c(2, 8), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)

    yl <- spazio(range(x$parte_costante, x$parte_caricamenti, 0))
    plot(x$mese, x$parte_caricamenti, type = "n", ylim = yl, xaxt = "n", xlab = "",
         ylab = "pp per month", main = "", bty = "n")
    griglia(yl)
    abline(h = 0, col = muted, lwd = 1)
    lines(x$mese, x$parte_costante, col = col_cost, lwd = 2, lty = 2)
    lines(x$mese, x$parte_caricamenti, col = col_tau, lwd = 2)
    points(x$mese, x$parte_caricamenti, col = col_tau, pch = 16, cex = 0.7)
    asse_x()
    title(main = "(b) Decomposition: constant part and loadings part",
          adj = 0, font.main = 1, cex.main = 1, col.main = ink)
    legend("topleft", c("constant part", "loadings part"), col = c(col_cost, col_tau),
           lwd = 2, lty = c(2, 1), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)
    invisible(dev.off())
  }
  figura("std")
  figura("nostd")
  cat("Scritti in", out_dir, ":", paste(list.files(out_dir), collapse = ", "), "\n")
}

# =====================================================================
# 15_bai_ng.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.3: imputazione fattoriale di Bai e Ng (2021), algoritmo
# tall-wide alle divisioni, k = 2 (memorandum v2.15, Sez. 9.4, 9.5, 9.9;
# scelte in docs/scelte_cv.md, sezioni 1, 2 e 7; regola rho_2 >= 0,71
# superata nello step 3.0, docs/fase3/diagnostica_rho.md).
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
passo_15_bai_ng <- function() {
  library(data.table)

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
}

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
passo_17_benchmark_ols <- function() {
  library(data.table)

  # --- Dati, funzioni e ols_prev dello script 07 (senza il ciclo della CV) ----------
  # Tutto in un ambiente a parte, per non sovrascrivere out_dir, leggi, ecc.
  script07 <- corpo_passo("02_cross_validation.R", "passo_07_cv_previsioni")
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
}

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
#      blocchi di 36 mesi consecutivi; per ogni h la distribuzione degli errori
#      (mensili e cumulati) sui 181 blocchi da' la banda al 95%, e per il
#      cumulato anche il p-value.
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
passo_18_farmtreat <- function() {
  library(data.table)
  library(glmnet)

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
  q <- function(M, p) apply(M, 2, quantile, probs = p, names = FALSE)

  stime <- lapply(names(k_ft), function(v) {
    ft  <- farmtreat(Z[[v]], y_hr$TOTAL, pre, k_ft[[v]], v == "std")
    eff <- y_hr$TOTAL[post] - ft$cf[post]                     # effetto mensile
    cum <- cumsum(eff)                                        # effetto cumulato sul livello
    B   <- blocchi(y_hr$TOTAL[pre] - ft$cf[pre])              # 181 x 36, errori mensili del pre
    Bc  <- t(apply(B, 1, cumsum))                             # 181 x 36, errori cumulati
    stopifnot(dim(B) == c(181, 36))
    list(ft = ft, mensile = data.table(
      serie = "TOTAL", versione = v, k = k_ft[[v]], mese = date[post], h = seq_len(T1),
      osservato = y_hr$TOTAL[post], controfattuale = ft$cf[post], effetto = eff,
      # banda al 95%: effetto meno i quantili 97,5% e 2,5% degli errori dei blocchi
      banda_inf = eff - q(B, 0.975), banda_sup = eff - q(B, 0.025),
      cumulato = cum, cum_banda_inf = cum - q(Bc, 0.975), cum_banda_sup = cum - q(Bc, 0.025),
      # p-value: quota di blocchi con |errore cumulato| >= |cumulato|, contando anche il nostro
      cum_p_blocchi = (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1)))
  })
  names(stime) <- names(k_ft)
  mensile <- rbindlist(lapply(stime, `[[`, "mensile"))

  # --- 6. Test all'impatto, gennaio 2023, solo std ------------------------------------------------
  rmse_cv <- fread(file.path(path_output, "fase2_cv", "rmse_cv.csv"))[metodo == "FarmTreat" & k == 14 & versione == "std"]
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
  cat("1. RMSE a h = 1 ricalcolato dagli errori della CV = rmse_cv.csv: OK (61 errori TOTAL, 60 CP111)\n\n")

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
  cat("2. Lasso sul pre vero (TOTAL)\n")
  print(lasso, row.names = FALSE, digits = 3)
  sink()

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
}

# =====================================================================
# 19_tre_numeri.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.5: i tre numeri di sintesi (memorandum v2.15, Sez. 9
# "Esiti croati" e "Dall'effetto sull'inflazione all'effetto sul livello";
# scelte in docs/scelte_cv.md, sezioni 1, 2, 4, 5, 7 e 8). Versione std,
# punti percentuali sul livello dei prezzi.
#
# TOTAL
#   A. impatto a gennaio 2023 (test principale, sezione 5):
#      FarmTreat k = 14; t = effetto / RMSE a h = 1 della CV;
#      p empirico = (1 + #{|e| >= |effetto|}) / (n + 1), n = 61 errori;
#      robustezza: benchmark OLS e Bai e Wang pre, ciascuno con i suoi errori;
#      confronto: Bai e Ng (ristima e tall-wide) solo se rho2 >= 0,71, solo
#      l'effetto, senza test (sezione 7.1: "impatto come confronto").
#   B. cumulato a dicembre 2023 e C. a dicembre 2025: FarmTreat, con banda e
#      p-value dei blocchi di 36 mesi di residui del pre (gia' calcolati da
#      18_farmtreat.R, sezione 8; qui non si ricalcolano).
#   D. effetto medio sui 36 mesi di Bai e Wang e Bai e Ng con il loro
#      intervallo, come gia' prodotti da 14_bai_wang.R e 15_bai_ng.R
#      (non si usano per il cumulato).
# CP111
#   impatto a gennaio 2023 (sezione 4), come per TOTAL con n = 60 errori (senza
#   la finestra con gennaio 2017); robustezza OLS e Bai e Wang.
#   Cumulato solo descrittivo, per l'appendice: percorso di FarmTreat (k = 14,
#   std). 18_farmtreat.R per CP111 salva solo l'impatto, quindi il percorso si
#   ricalcola qui con la stessa funzione farmtreat() e gli stessi dati dello
#   script 18 (presi dal suo codice, non riscritti), con il controllo che il
#   mese di gennaio 2023 coincida con farmtreat_sintesi.csv. Nessuna banda.
#
# Nessuna stima nuova per TOTAL: tutto si legge dagli output di 14, 15, 17, 18
# e dagli errori della CV dello script 08. Niente altra inferenza.
#
# Controlli (se uno fallisce lo script si ferma):
#   1. errori della CV a h = 1: 61 per TOTAL, 60 per CP111 (esclusa solo
#      l'origine di dicembre 2016, con h = 1 a gennaio 2017), per ogni metodo;
#   2. RMSE ricalcolato dagli errori = rmse_cv.csv;
#   3. soglie 1,96 x RMSE = scaletta (0,47 / 0,51 / 0,46; 0,65 / 0,72 / 0,66)
#      entro 0,006 punti (Bai e Wang su TOTAL: 0,455);
#   4. t e p di FarmTreat e Bai e Wang = quelli gia' salvati da 18 e 14;
#   5. cumulato di FarmTreat = somma degli effetti mensili; dicembre 2023 e
#      dicembre 2025 = farmtreat_sintesi.csv;
#   6. rho2 (TOTAL std) letto da diagnostica_rho.csv, per la regola di Bai e Ng;
#   7. CP111: gennaio 2023 del percorso ricalcolato = impatto di 18_farmtreat.R.
#
# Input:  output/fase2_cv/errori_cv.csv, output/fase2_cv/rmse_cv.csv
#         output/fase3_stime/farmtreat_{mensile,sintesi}.csv  (18_farmtreat.R)
#         output/fase3_stime/bai_wang_sintesi.csv             (14_bai_wang.R)
#         output/fase3_stime/bai_ng_sintesi.csv               (15_bai_ng.R)
#         output/fase3_stime/benchmark_ols_mensile.csv        (17_benchmark_ols.R)
#         output/fase3_stime/diagnostica_rho.csv              (13_diagnostica_rho.R)
#         R/fase3_stime/18_farmtreat.R (funzione e dati, solo per il percorso di CP111)
# Output: output/fase3_stime/tre_numeri_sintesi.csv
#         output/fase3_stime/tre_numeri_cumulati.csv
#         output/fase3_stime/controlli_19_tre_numeri.txt
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================
passo_19_tre_numeri <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase3_stime")
  cv_dir  <- file.path(path_output, "fase2_cv")
  leggi_out <- function(f) fread(file.path(out_dir, f))
  z975 <- qnorm(0.975)                         # come in 14_bai_wang.R e 18_farmtreat.R
  k_ft <- 14L                                  # FarmTreat std (scelte_cv.md, sezione 1)
  gen23 <- as.Date("2023-01-01")

  # --- Input ------------------------------------------------------------------------------------
  errori <- fread(file.path(cv_dir, "errori_cv.csv"))
  rmse_cv <- fread(file.path(cv_dir, "rmse_cv.csv"))
  ft_m <- leggi_out("farmtreat_mensile.csv")
  ft_s <- leggi_out("farmtreat_sintesi.csv")
  bw_s <- leggi_out("bai_wang_sintesi.csv")
  bn_s <- leggi_out("bai_ng_sintesi.csv")
  ols_m <- leggi_out("benchmark_ols_mensile.csv")
  rho  <- leggi_out("diagnostica_rho.csv")
  ft_m[, mese := as.Date(mese)]
  ols_m[, mese := as.Date(mese)]

  sink(file.path(out_dir, "controlli_19_tre_numeri.txt"), split = TRUE)
  ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }
  cat("=== Controlli di 19_tre_numeri.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

  # --- 1-3. Errori della CV a h = 1 e soglie ------------------------------------------------------
  metodi_test <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre")
  soglia_scaletta <- data.table(
    serie  = rep(c("TOTAL", "CP111"), each = 3),
    metodo = rep(metodi_test, 2),
    soglia_scaletta = c(0.47, 0.51, 0.46, 0.65, 0.72, 0.66))

  err_h1 <- errori[h == 1 & versione == "std" & metodo %in% metodi_test &
                     (metodo != "FarmTreat" | k == k_ft)]
  esclusi <- err_h1[usata == FALSE]
  err_h1 <- err_h1[usata == TRUE]

  cv <- err_h1[, .(n_errori_cv = .N, rmse_cv_h1 = sqrt(mean(err_liv^2)),
                   max_abs_err = max(abs(err_liv))), by = .(serie, metodo)]
  cv <- merge(cv, rmse_cv[h == 1 & versione == "std" & metodo %in% metodi_test &
                            (metodo != "FarmTreat" | k == k_ft), .(serie, metodo, rmse_file = rmse)],
              by = c("serie", "metodo"))
  cv <- merge(cv, soglia_scaletta, by = c("serie", "metodo"))
  cv[, soglia := z975 * rmse_cv_h1]

  cat("1-3. Errori della CV a h = 1 (std), RMSE e soglie\n")
  print(cv[, .(serie, metodo, n_errori_cv, rmse_cv_h1, rmse_file, soglia, soglia_scaletta, max_abs_err)],
        row.names = FALSE, digits = 4)
  cat("   esclusi dal filtro di gennaio 2017:\n")
  print(esclusi[, .(serie, metodo, data_origine, mese_h)], row.names = FALSE)
  ok1 <- nrow(cv) == 6 &&
    all(cv[serie == "TOTAL", n_errori_cv] == 61) && all(cv[serie == "CP111", n_errori_cv] == 60) &&
    nrow(esclusi) == 3 && all(esclusi$serie == "CP111") &&
    all(as.Date(esclusi$mese_h) == as.Date("2017-01-01"))
  ok2 <- all(abs(cv$rmse_cv_h1 - cv$rmse_file) < 1e-5)
  ok3 <- all(abs(cv$soglia - cv$soglia_scaletta) < 0.006)
  cat("   1 (61 errori TOTAL, 60 CP111):", ok1, "| 2 (RMSE = rmse_cv.csv):", ok2,
      "| 3 (soglie = scaletta):", ok3, "\n\n")
  if (!(ok1 && ok2 && ok3)) ferma("Errori della CV o soglie diversi dall'atteso: nessuna sintesi.")

  # --- 6. rho2 per la regola di Bai e Ng ------------------------------------------------------------
  rho2 <- rho[ruolo == "regola" & serie == "TOTAL" & versione == "std", rho2]
  if (length(rho2) != 1) ferma("rho2 della regola non trovato in diagnostica_rho.csv.")
  usa_bn <- rho2 >= 0.71
  cat("6. rho2 (TOTAL std, regola):", rho2, "->", if (usa_bn) "Bai e Ng come confronto" else
        "Bai e Ng non si usa (appendice)", "\n\n")

  # --- A. Effetti all'impatto, gennaio 2023 -----------------------------------------------------------
  eff_imp <- rbind(
    data.table(serie = "TOTAL", metodo = "FarmTreat",
               effetto = ft_m[serie == "TOTAL" & versione == "std" & h == 1, effetto]),
    data.table(serie = "CP111", metodo = "FarmTreat",
               effetto = ft_s[serie == "CP111" & versione == "std" & quantita == "impatto_gen2023", stima]),
    ols_m[mese == gen23, .(serie, metodo = "OLS_benchmark", effetto)],
    bw_s[versione == "std" & quantita == "impatto_gen2023", .(serie, metodo = "BaiWang_pre", effetto = stima)])
  if (nrow(eff_imp) != 6 || anyNA(eff_imp$effetto)) ferma("Effetti all'impatto mancanti.")

  imp <- merge(eff_imp, cv, by = c("serie", "metodo"))
  imp[, t := effetto / rmse_cv_h1]
  imp[, p_value := mapply(function(s, m, d) {
    e <- err_h1[serie == s & metodo == m, err_liv]
    (1 + sum(abs(e) >= abs(d))) / (length(e) + 1)
  }, serie, metodo, effetto)]

  # 4. t e p uguali a quelli gia' salvati (FarmTreat: script 18; Bai e Wang: script 14)
  salvati <- rbind(ft_s[versione == "std" & quantita == "impatto_gen2023", .(serie, metodo = "FarmTreat", t, p_value)],
                   bw_s[versione == "std" & quantita == "impatto_gen2023",
                        .(serie, metodo = "BaiWang_pre", t = statistica, p_value)])
  c4 <- merge(imp[, .(serie, metodo, t, p_value)], salvati, by = c("serie", "metodo"),
              suffixes = c("", "_salvato"))
  cat("4. t e p ricalcolati contro quelli di 18_farmtreat.R e 14_bai_wang.R\n")
  print(c4, row.names = FALSE, digits = 6)
  ok4 <- nrow(c4) == 4 && all(abs(c4$t - c4$t_salvato) < 1e-5) &&
    all(abs(c4$p_value - c4$p_value_salvato) < 1e-5)
  cat("   esito:", ok4, "\n\n")
  if (!ok4) ferma("t o p diversi da quelli gia' salvati.")

  ruolo_di <- c(FarmTreat = "principale", OLS_benchmark = "robustezza", BaiWang_pre = "robustezza")
  imp[, `:=`(esito = "impatto_gen2023", ruolo = ruolo_di[metodo], metodo_p = "empirico sulla CV",
             banda_inf = NA_real_, banda_sup = NA_real_,
             significativo_t = ifelse(abs(t) >= z975, "si", "no"),
             significativo_p = ifelse(p_value < 0.05, "si", "no"),
             nota = paste0(n_errori_cv, " errori della CV a h = 1; p = (1 + #{|e| >= |effetto|}) / ",
                           n_errori_cv + 1))]

  # Bai e Ng: solo l'effetto, come confronto, se rho2 >= 0,71 (scelte_cv.md, sezioni 2 e 7.1)
  bn_imp <- data.table(serie = "TOTAL", metodo = c("BaiNg_ristima", "BaiNg_tw"),
                       esito = "impatto_gen2023", ruolo = "confronto (descrittivo)")
  if (usa_bn) {
    bn_g23 <- bn_s[serie == "TOTAL" & versione == "std" & quantita == "gen2023_osservato_meno_controfattuale"]
    bn_imp[, effetto := bn_g23$stima[match(sub("BaiNg_", "", metodo), bn_g23$metodo)]]
    if (anyNA(bn_imp$effetto)) ferma("Effetto di Bai e Ng a gennaio 2023 mancante in bai_ng_sintesi.csv.")
    bn_imp[, nota := paste0("rho2 = ", format(rho2, nsmall = 4), " >= 0,71; solo effetto, nessun test (15_bai_ng.R)")]
  } else {
    bn_imp[, effetto := NA_real_]
    bn_imp[, nota := paste0("rho2 = ", format(rho2, nsmall = 4), " < 0,71: Bai e Ng in appendice")]
  }

  # --- B, C. Cumulati di FarmTreat (TOTAL), dai blocchi dello script 18 --------------------------------
  tot <- ft_m[serie == "TOTAL" & versione == "std"][order(h)]
  c5a <- max(abs(cumsum(tot$effetto) - tot$cumulato))
  cum <- tot[h %in% c(12, 36), .(serie, metodo = "FarmTreat",
                                  esito = ifelse(h == 12, "cumulato_dic2023", "cumulato_dic2025"),
                                  ruolo = "principale", effetto = cumulato,
                                  banda_inf = cum_banda_inf, banda_sup = cum_banda_sup,
                                  p_value = cum_p_blocchi, metodo_p = "blocchi del pre")]
  c5 <- merge(cum[, .(esito, effetto, p_value)],
              ft_s[serie == "TOTAL" & versione == "std", .(esito = quantita, stima, p_salvato = p_value)],
              by = "esito")
  cat("5. Cumulato di FarmTreat (TOTAL std): max |somma degli effetti - cumulato| =", format(c5a, digits = 2), "\n")
  print(c5, row.names = FALSE, digits = 6)
  ok5 <- c5a < 1e-4 && nrow(c5) == 2 && all(abs(c5$effetto - c5$stima) < 1e-6) &&
    all(abs(c5$p_value - c5$p_salvato) < 1e-6)
  cat("   esito:", ok5, "\n\n")
  if (!ok5) ferma("Cumulati di FarmTreat incoerenti con farmtreat_sintesi.csv.")
  cum[, `:=`(significativo_p = ifelse(p_value < 0.05, "si", "no"),
             nota = "banda al 95% e p-value dai 181 blocchi di 36 mesi di residui del pre (18_farmtreat.R)")]

  # --- D. Effetto medio sui 36 mesi di Bai e Wang e Bai e Ng (solo lettura) ----------------------------
  medio <- rbind(
    bw_s[serie == "TOTAL" & versione == "std" & quantita == "effetto_medio_36_mesi",
         .(serie, metodo = "BaiWang_pre", effetto = stima, banda_inf = ic_inf, banda_sup = ic_sup, p_value,
           metodo_p = "HAC (14_bai_wang.R)", nota = "IC al 95%; non si usa per il cumulato")],
    if (usa_bn) bn_s[serie == "TOTAL" & versione == "std" & quantita == "effetto_medio_36_mesi" &
                       metodo %in% c("ristima", "tw"),
                     .(serie, metodo = paste0("BaiNg_", metodo), effetto = stima, banda_inf = ic_inf,
                       banda_sup = ic_sup, p_value, metodo_p = "varianza della sezione 7.2 (15_bai_ng.R)",
                       nota = "IC al 95%; non si usa per il cumulato")])
  medio[, `:=`(esito = "effetto_medio_36_mesi",
               ruolo = ifelse(metodo == "BaiNg_tw", "confronto", "effetto medio"),
               significativo_p = ifelse(p_value < 0.05, "si", "no"))]

  # --- Tabella di sintesi -------------------------------------------------------------------------------
  colonne <- c("serie", "esito", "metodo", "ruolo", "effetto", "rmse_cv_h1", "soglia", "soglia_scaletta",
               "t", "n_errori_cv", "p_value", "metodo_p", "banda_inf", "banda_sup",
               "significativo_t", "significativo_p", "nota")
  sintesi <- rbind(imp, bn_imp, cum, medio, fill = TRUE)[, ..colonne]
  ord_esito <- c("impatto_gen2023", "cumulato_dic2023", "cumulato_dic2025", "effetto_medio_36_mesi")
  ord_met <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre", "BaiNg_ristima", "BaiNg_tw")
  sintesi <- sintesi[order(match(serie, c("TOTAL", "CP111")), match(esito, ord_esito), match(metodo, ord_met))]

  # --- 7. CP111: percorso di FarmTreat (appendice, descrittivo) ------------------------------------------
  # Funzione e dati dallo script 18, eseguendone solo la parte che precede i
  # controlli (fino alla definizione di D_di), in un ambiente a parte.
  script18 <- corpo_passo("03_stime.R", "passo_18_farmtreat")
  is_def <- function(x, nome) is.call(x) && identical(x[[1]], as.name("<-")) &&
    identical(x[[2]], as.name(nome))
  fine18 <- which(sapply(script18, is_def, nome = "D_di"))
  if (length(fine18) != 1) ferma("Definizione di D_di non trovata nel passo 18 di 03_stime.R.")
  s18 <- new.env()
  for (x in script18[seq_len(fine18)]) eval(x, envir = s18)

  ft_cp <- with(s18, farmtreat(Z$std, y_hr$CP111, pre, k_ft[["std"]], TRUE, imp17))
  eff_cp <- s18$y_hr$CP111[s18$post] - ft_cp$cf[s18$post]
  imp_cp_salvato <- ft_s[serie == "CP111" & versione == "std" & quantita == "impatto_gen2023", stima]
  c7 <- abs(eff_cp[1] - imp_cp_salvato)
  cat("7. CP111, gennaio 2023 del percorso ricalcolato contro 18_farmtreat.R: differenza", format(c7, digits = 2), "\n")
  ok7 <- length(eff_cp) == 36 && s18$date[s18$post[1]] == gen23 && c7 < 1e-6
  cat("   esito:", ok7, "\n\n")
  if (!ok7) ferma("Percorso di CP111 diverso dall'impatto di 18_farmtreat.R.")

  cumulati <- rbind(
    tot[, .(serie, metodo = "FarmTreat", uso = "testo (bande dei blocchi)", mese, h, effetto, cumulato,
            cum_banda_inf, cum_banda_sup, cum_p_blocchi)],
    data.table(serie = "CP111", metodo = "FarmTreat", uso = "appendice, solo descrittivo",
               mese = s18$date[s18$post], h = seq_along(eff_cp), effetto = eff_cp, cumulato = cumsum(eff_cp),
               cum_banda_inf = NA_real_, cum_banda_sup = NA_real_, cum_p_blocchi = NA_real_))

  cat("Sintesi dei controlli: 1 =", ok1, "| 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4,
      "| 5 =", ok5, "| 7 =", ok7, "\n")
  sink()

  # --- Salvataggio ----------------------------------------------------------------------------------------
  arrotonda <- function(d) {
    num <- names(d)[sapply(d, is.double)]
    d[, (num) := lapply(.SD, round, 6), .SDcols = num]
  }
  fwrite(arrotonda(copy(sintesi)),  file.path(out_dir, "tre_numeri_sintesi.csv"))
  fwrite(arrotonda(copy(cumulati)), file.path(out_dir, "tre_numeri_cumulati.csv"))
  cat("\nScritti tre_numeri_sintesi.csv, tre_numeri_cumulati.csv, controlli_19_tre_numeri.txt in", out_dir, "\n")
}

# =====================================================================
# 20_persistenza.R
# Gradino o rampa? Figura del paper (Results, "A step or a ramp?").
#
# Solo numeri gia' prodotti dai passi 14, 15, 17 e 18: nessuna stima nuova.
# TOTAL, versione standardizzata, gennaio 2023 - dicembre 2025. Due pannelli:
#   A. inflazione mensile croata osservata e controfattuali dei quattro metodi
#      (FarmTreat k = 14, Bai e Ng con ristima, Bai e Wang pre, benchmark OLS);
#   B. effetto cumulato sul livello dei prezzi (somma degli effetti mensili):
#      FarmTreat con la banda al 95% dei 181 blocchi del pre; Bai e Ng (theta),
#      Bai e Wang (tau*) e OLS solo descrittivi, senza bande.
# Controllo: il cumulato di FarmTreat ricalcolato come somma degli effetti
# coincide con quello salvato (se no, si ferma).
#
# Input:  output/fase3_stime/{farmtreat,bai_ng,bai_wang,benchmark_ols}_mensile.csv
# Output: output/fase3_stime/figure/persistenza_TOTAL.png
# =====================================================================
passo_20_persistenza <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase3_stime")
  fig_dir <- file.path(out_dir, "figure")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)
  leggi_out <- function(f) fread(file.path(out_dir, f))

  ft  <- leggi_out("farmtreat_mensile.csv")[serie == "TOTAL" & versione == "std"][order(h)]
  bn  <- leggi_out("bai_ng_mensile.csv")[serie == "TOTAL" & versione == "std" & metodo == "ristima"][order(mese)]
  bw  <- leggi_out("bai_wang_mensile.csv")[serie == "TOTAL" & versione == "std"][order(mese)]
  ols <- leggi_out("benchmark_ols_mensile.csv")[serie == "TOTAL"][order(mese)]

  mesi <- as.Date(ft$mese)
  for (d in list(bn, bw, ols)) stopifnot(length(mesi) == 36, identical(as.Date(d$mese), mesi))
  stopifnot(max(abs(ft$osservato - bn$osservato)) < 1e-6)
  diff_cum <- max(abs(cumsum(ft$effetto) - ft$cumulato))
  cat("Controllo: max |somma degli effetti - cumulato| di FarmTreat =", format(diff_cum, digits = 2), "\n")
  if (diff_cum > 1e-4) stop("Cumulato di FarmTreat incoerente: nessuna figura.")

  controfattuali <- list("FarmTreat" = ft$controfattuale, "Bai and Ng" = bn$controfattuale,
                         "Bai and Wang" = bw$controfattuale_pre, "Benchmark OLS" = ols$previsione_ols)
  effetti <- list("FarmTreat" = ft$effetto, "Bai and Ng" = bn$theta,
                  "Bai and Wang" = bw$tau_star, "Benchmark OLS" = ols$effetto)
  col <- c("FarmTreat" = "#2a78d6", "Bai and Ng" = "#eb6834", "Bai and Wang" = "#1baf7a",
           "Benchmark OLS" = "#eda100")
  lty <- c("FarmTreat" = 1, "Bai and Ng" = 2, "Bai and Wang" = 4, "Benchmark OLS" = 3)
  ink <- "#0b0b0b"; ink2 <- "#52514e"; grid_col <- "#e4e3df"; surf <- "#fcfcfb"
  anni <- as.Date(c("2023-01-01", "2024-01-01", "2025-01-01", "2026-01-01"))

  pannello <- function(yl, titolo, ylab) {
    plot(range(mesi), yl, type = "n", xaxt = "n", yaxt = "n", xlab = "", ylab = "", bty = "n")
    rect(par("usr")[1], par("usr")[3], par("usr")[2], par("usr")[4], col = surf, border = NA)
    abline(h = pretty(yl), col = grid_col, lwd = 0.8)
    abline(h = 0, col = ink2, lwd = 0.8)
    axis(1, at = anni, labels = format(anni, "%Y"), col = ink2, col.axis = ink2)
    axis(2, las = 1, col = ink2, col.axis = ink2)
    title(ylab = ylab, col.lab = ink2)
    title(main = titolo, adj = 0, font.main = 1, cex.main = 1.05, col.main = ink)
  }

  png(file.path(fig_dir, "persistenza_TOTAL.png"), width = 13, height = 4.8, units = "in", res = 160)
  par(mfrow = c(1, 2), mar = c(2.5, 4.5, 2.5, 1), mgp = c(3, 0.6, 0), tcl = -0.3)

  # A. inflazione osservata e controfattuali
  yl <- range(ft$osservato, unlist(controfattuali))
  yl[2] <- yl[2] + 0.35 * diff(yl)                                  # spazio per la legenda
  pannello(yl, "A. Monthly inflation: observed and counterfactuals", "percentage points per month")
  lines(mesi, ft$osservato, col = ink, lwd = 2.2)
  for (n in names(controfattuali)) lines(mesi, controfattuali[[n]], col = col[n], lwd = 1.6, lty = lty[n])
  legend("topright", c("Croatia, observed", names(controfattuali)), col = c(ink, col), lwd = c(2.2, rep(1.6, 4)),
         lty = c(1, lty), bty = "n", cex = 0.8, ncol = 2)

  # B. effetto cumulato sul livello
  cum <- lapply(effetti, cumsum)
  yl <- range(ft$cum_banda_inf, ft$cum_banda_sup, unlist(cum), 0)
  yl[2] <- yl[2] + 0.2 * diff(yl)
  pannello(yl, "B. Cumulated effect on the price level", "percentage points")
  polygon(c(mesi, rev(mesi)), c(ft$cum_banda_inf, rev(ft$cum_banda_sup)),
          col = adjustcolor(col["FarmTreat"], alpha.f = 0.15), border = NA)
  for (n in names(cum)) lines(mesi, cum[[n]], col = col[n], lwd = if (n == "FarmTreat") 2.2 else 1.6, lty = lty[n])
  etichette <- vapply(names(cum), function(n) sprintf("%s: %.1f in Dec 2025%s", n, tail(cum[[n]], 1),
                                                      if (n == "FarmTreat") "" else " (descriptive)"), "")
  legend("topleft", c("FarmTreat, 95% band (blocks)", etichette),
         col = c(adjustcolor(col["FarmTreat"], alpha.f = 0.15), col), lwd = c(8, 2.2, rep(1.6, 3)),
         lty = c(1, lty), bty = "n", cex = 0.8)
  invisible(dev.off())
  cat("Scritta", file.path(fig_dir, "persistenza_TOTAL.png"), "\n")
}

# --- Esecuzione dei passi, in ordine --------------------------------------
esegui_passo(passo_13_diagnostica_rho)
esegui_passo(passo_14_bai_wang)
esegui_passo(passo_14b_paper_bai_wang)
esegui_passo(passo_15_bai_ng)
esegui_passo(passo_17_benchmark_ols)
esegui_passo(passo_18_farmtreat)
esegui_passo(passo_19_tre_numeri)
esegui_passo(passo_20_persistenza)
