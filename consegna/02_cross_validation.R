# =========================================================================
# 02_cross_validation.R
# Fase 2 - Cross-validation rolling sul pre-trattamento
#
# Ogni passo e' una funzione (passo_XX_...) con, sopra, la descrizione di cosa
# fa, dei suoi input e dei suoi output. In fondo al file i passi vengono
# eseguiti in ordine. Da lanciare dalla cartella principale della consegna,
# dopo i file delle fasi precedenti:  Rscript 02_cross_validation.R
# I percorsi citati nelle descrizioni (R/fase.../NN_nome.R) sono i nomi
# originali dei passi, ora funzioni di questo file.
# =========================================================================

source("00_setup.R")

# =====================================================================
# 07_cv_previsioni.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.1-2.3 della scaletta (memorandum v2.13, Sez. 10):
# cross-validation rolling-origin sul solo pre-trattamento. Lo script salva
# le PREVISIONI mese per mese; errori, RMSE, scelta di k ed effetto minimo
# rilevabile (step 2.4-2.7) si calcolano dopo, a partire da questo file.
#
#   2.1 Schema: 216 mesi pre (gen 2005 - dic 2022), finestra iniziale 120 mesi,
#       crescente, orizzonte 36, 61 origini (la prima stima gen 2005 - dic 2014
#       e prevede 2015-2017, l'ultima stima fino a dic 2019 e prevede 2020-2022).
#       A ogni origine si ricalcola tutto da capo:
#       - Croazia (HR_TOTAL, HR_CP111): medie stagionali a due blocchi
#         (2005-2012, dal 2013) sui soli mesi fino all'origine; per CP111
#         gennaio 2017 escluso dalla media dei gennaio e impulso nella
#         regressione pre (solo se cade nella finestra di stima; nella
#         previsione vale 0). La serie croata non si standardizza mai.
#       - Controlli e benchmark: un set di 12 medie stagionali e (solo per i
#         controlli) standardizzazione sui mesi fino alla fine della finestra
#         di previsione (origine + 36); PCA sugli stessi mesi.
#   2.2 Metodi: benchmark OLS (stessa voce nei 25 paesi); PCR e FarmTreat ai
#       gruppi per k = 1..cv_k_max (lasso dei residui con penalita' scelta col
#       BIC); Bai e Wang parte pre (PCR alle divisioni, k = k_bai_wang fisso).
#       Bai e Ng (2021) tall-wide alle divisioni, k = k_bai_wang, senza e con
#       ristima (Silvia, memorandum Sez. 9.4; vedi la funzione bai_ng).
#   2.3 Due versioni, con l'opzione standardizza della stessa funzione:
#       controlli standardizzati (std, principale) e solo centrati (nostd).
#       Nel lasso glmnet usa standardize = standardizza (lo script 05 lasciava
#       il default TRUE anche nella versione non standardizzata).
#
# Regola d'oro: nessun dato croato dopo l'origine entra nelle stime della
# finestra (medie stagionali, coefficienti, lasso); i controlli arrivano al
# massimo a dicembre 2022, mai nel post.
#
# Input:  data/processed/croazia/hr_inflazione_grezza.rds
#         data/processed/controlli_gruppi/controlli_gruppi_inflazione_grezza.rds
#         data/processed/controlli_divisioni/controlli_divisioni_inflazione_grezza.rds
#         data/processed/benchmark/benchmark_TOTAL_inflazione_grezza.rds
#         (benchmark di CP111: colonne *_CP111 dei gruppi)
#         data/processed/supporto/calendario.rds
# Output: output/fase2_cv/previsioni_cv.csv.gz e .rds (formato in R/fase2_cv/README.md;
#         csv compresso con gzip: con k fino a 40 il csv sarebbe di 55 MB)
#         output/fase2_cv/lasso_selezione_cv.csv e .rds
#         output/fase2_cv/diagnostica_bai_ng.csv       (rotazione di Bai e Ng per origine)
#         output/fase2_cv/figure/bai_ng_correlazione_canonica.png
#         output/fase2_cv/controlli_cv.txt             (controlli 1-8 del report)
# Prima volta: install.packages(c("data.table", "glmnet"))
# Da eseguire dalla cartella principale del progetto. Tempo: circa 3 minuti.
# =====================================================================
passo_07_cv_previsioni <- function() {
  library(data.table)
  library(glmnet)

  out_dir <- file.path(path_output, "fase2_cv")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  serie_hr <- c("TOTAL", "CP111")

  # --- Dati grezzi (variazioni mensili non destagionalizzate) ---------------
  leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))
  hr   <- leggi("croazia", "hr_inflazione_grezza.rds")
  grp  <- leggi("controlli_gruppi", "controlli_gruppi_inflazione_grezza.rds")
  div  <- leggi("controlli_divisioni", "controlli_divisioni_inflazione_grezza.rds")
  bt   <- leggi("benchmark", "benchmark_TOTAL_inflazione_grezza.rds")
  cal  <- leggi("supporto", "calendario.rds")

  date <- as.Date(cal$time)
  for (d in list(hr, grp, div, bt)) stopifnot(identical(as.Date(d$time), date))
  mat <- function(d, col = setdiff(names(d), "time")) as.matrix(d[, ..col])

  X_ctrl <- list(gruppi = mat(grp), divisioni = mat(div))
  col_bench_cp111 <- paste0(donor_countries, "_CP111")
  X_bench <- list(TOTAL = mat(bt, paste0(donor_countries, "_TOTAL")),
                  CP111 = mat(grp, col_bench_cp111))
  Y_hr <- mat(hr, paste0("HR_", serie_hr))
  colnames(Y_hr) <- serie_hr

  TT    <- length(date)
  T0    <- sum(date <= last_pre)
  mese  <- cal$mese
  blocco <- cal$blocco_hr
  imp17 <- cal$impulso_CP111_2017 == 1
  stopifnot(T0 == 216, date[1] == sample_start, date[T0] == last_pre,
            ncol(X_ctrl$gruppi) == 1113, ncol(X_ctrl$divisioni) == 325,
            ncol(X_bench$TOTAL) == 25, ncol(X_bench$CP111) == 25,
            !anyNA(Y_hr), !anyNA(X_ctrl$gruppi), !anyNA(X_ctrl$divisioni),
            sum(imp17) == 1, date[imp17] == as.Date("2017-01-01"))

  origini <- cv_initial_window:(T0 - cv_horizon)
  stopifnot(length(origini) == 61, max(origini) + cv_horizon <= T0)
  cat("Origini:", length(origini), "- prima:", format(date[min(origini)]),
      "- ultima:", format(date[max(origini)]), "\n")

  # --- Trasformazioni per finestra --------------------------------------------
  # Croazia: medie a due blocchi sui mesi 1..o (CP111 senza gennaio 2017).
  # Restituisce la serie destagionalizzata su tutti i mesi 1..TT; i mesi dopo o
  # servono solo come "vero" da confrontare con la previsione.
  hr_destag <- function(s, o) {
    y   <- Y_hr[, s]
    est <- seq_len(TT) <= o
    if (s == "CP111") est <- est & !imp17
    out <- y
    for (b in 1:2) for (m in 1:12) {
      sel <- blocco == b & mese == m
      out[sel] <- y[sel] - mean(y[sel & est])
    }
    out
  }

  # Controlli e benchmark: 12 medie sui mesi 1..e; restituisce le righe 1..e
  destag_ctrl <- function(X, e) {
    X <- X[1:e, , drop = FALSE]
    m <- mese[1:e]
    for (mm in 1:12) {
      sel <- m == mm
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    X
  }

  # Lasso con penalita' scelta dal BIC (come lasso_bic dello script 05), ma con
  # standardize esplicito. Restituisce la previsione e le serie selezionate.
  lasso_bic <- function(Xe, ye, Xf, standardize) {
    fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100,
                  standardize = standardize)
    n   <- length(ye)
    rss <- (1 - fit$dev.ratio) * fit$nulldev
    bic <- n * log(rss / n) + fit$df * log(n)
    bic[fit$df > n / 4] <- Inf
    j   <- which.min(bic)
    b   <- fit$beta[, j]
    list(pred = drop(predict(fit, Xf, s = fit$lambda[j])),
         sel = names(b)[b != 0], lambda = fit$lambda[j])
  }

  # PCA con la normalizzazione di Bai e Ng: Z ~ F L', F'F / n = I
  pca_fl <- function(Z, k) {
    sv <- svd(Z, nu = k, nv = k)
    list(F = sv$u * sqrt(nrow(Z)), L = sv$v %*% diag(sv$d[1:k], k) / sqrt(nrow(Z)))
  }

  # Bai e Ng (2021), algoritmo tall-wide (memorandum Sez. 9.4). La Croazia sta
  # accanto ai controlli in un pannello; dopo l'origine la sua colonna manca e si
  # riempie con la parte comune del modello fattoriale.
  #   p: PCA del blocco alto (controlli delle divisioni, mesi 1..e), come per Bai e Wang
  #   y: serie croata destagionalizzata, SOLO mesi 1..o
  #   salta: mesi croati trattati come mancanti anche prima dell'origine (CP111:
  #     gennaio 2017, l'equivalente dell'impulso negli altri metodi)
  #   D: impulso sui mesi 1..e (come in ols_prev), usato solo per la variante a
  #     proiezione (controllo)
  # Scelte (Silvia, 25 ottobre): la Croazia e' trattata come i controlli
  # (standardizzata con media e sd fino all'origine nella versione std, solo
  # centrata nella nostd) e riportata in punti percentuali alla fine; la costante
  # rende nulla la media del residuo croato nel pre, come l'intercetta di Bai e Wang.
  bai_ng <- function(p, y, o, tf, standardizza, salta = integer(0), D = NULL) {
    k  <- k_bai_wang
    e  <- nrow(p$Z)
    N  <- ncol(p$Z)
    Ft <- p$u[, 1:k, drop = FALSE] * sqrt(e)                       # 1. fattori tall
    Lt <- p$v[, 1:k, drop = FALSE] %*% diag(p$d[1:k], k) / sqrt(e)
    oss <- setdiff(seq_len(o), salta)                              # celle croate osservate
    mu  <- mean(y[oss])
    sc  <- if (standardizza) sd(y[oss]) else 1
    yc  <- (y - mu) / sc

    w   <- pca_fl(cbind(p$Z[oss, , drop = FALSE], yc[oss]), k)     # 2. blocco wide
    Lw  <- w$L[1:N, , drop = FALSE]
    B   <- solve(crossprod(Lw), crossprod(Lw, Lt))                 # 3. Lt ~ Lw B, H = B'
    comune <- drop(Ft %*% t(B) %*% w$L[N + 1, ])                   # parte comune croata, mesi 1..e
    a   <- mean(yc[oss] - comune[oss])
    tw  <- mu + sc * (a + comune[tf])                              # 4. controfattuale

    # 5. ristima: celle mancanti riempite col tall-wide, una sola PCA sul pannello completo
    y_pieno <- c(yc, a + comune[(o + 1):e])
    y_pieno[salta] <- a + comune[salta]
    f  <- pca_fl(cbind(p$Z, y_pieno - mean(y_pieno)), k)
    comune2 <- drop(f$F %*% f$L[N + 1, ])
    a2 <- mean(yc[oss] - comune2[oss])
    ristima <- mu + sc * (a2 + comune2[tf])

    # variante a proiezione (non salvata): Croazia pre sui fattori tall = Bai e Wang pre
    X  <- cbind(1, Ft, D)
    b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
    b[is.na(b)] <- 0
    proiezione <- drop(cbind(1, Ft[tf, , drop = FALSE]) %*% b[1:(k + 1)])

    # diagnostica della rotazione: R2 (non centrato) dei caricamenti dei controlli
    # per fattore e correlazioni canoniche tra fattori tall e wide nei mesi osservati
    r2 <- 1 - colSums((Lt - Lw %*% B)^2) / colSums(Lt^2)
    cc <- cancor(Ft[oss, , drop = FALSE], w$F)$cor
    list(tw = tw, ristima = ristima, proiezione = proiezione,
         diag = data.table(r2_f1 = r2[1], r2_f2 = r2[2], cc1 = cc[1], cc2 = cc[2]))
  }

  # --- Una versione della CV ----------------------------------------------------
  cv_versione <- function(standardizza) {
    versione <- if (standardizza) "std" else "nostd"
    prev  <- list()
    lasso <- list()
    diag_bn <- list()
    t_ini <- Sys.time()
    for (i in seq_along(origini)) {
      o  <- origini[i]
      e  <- o + cv_horizon
      hh <- seq_len(cv_horizon)
      tf <- o + hh                          # mesi previsti
      stopifnot(e <= T0)

      # PCA dei controlli sui mesi 1..e
      pca <- Map(function(X, kk) {
        Z  <- scale(destag_ctrl(X, e), center = TRUE, scale = standardizza)
        sv <- svd(Z, nu = kk, nv = kk)
        list(Z = Z, u = sv$u, d = sv$d[1:kk], v = sv$v)
      }, X_ctrl, c(gruppi = cv_k_max, divisioni = k_bai_wang))

      for (s in serie_hr) {
        y_all <- hr_destag(s, o)
        y     <- y_all[1:o]
        vero  <- y_all[tf]
        # impulso di gennaio 2017 per CP111, solo se cade nella finestra di stima
        D  <- matrix(numeric(0), e, 0)
        if (s == "CP111" && any(imp17[1:o])) D <- cbind(imp17 = as.numeric(imp17[1:e]))
        Df <- D
        if (ncol(D) > 0) Df[tf, ] <- 0

        salva <- function(metodo, pannello, k, previsto) {
          prev[[length(prev) + 1]] <<- data.table(
            origine = i, data_origine = date[o], serie = s, metodo = metodo,
            pannello = pannello, k = k, versione = versione, h = hh,
            mese = date[tf], previsto = previsto, vero = vero)
        }
        ols_prev <- function(R) {
          X  <- cbind(1, R, D)
          Xf <- cbind(1, R, Df)
          b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
          b[is.na(b)] <- 0
          list(pred = drop(Xf[tf, , drop = FALSE] %*% b),
               res  = y - drop(X[1:o, , drop = FALSE] %*% b))
        }

        # Benchmark OLS: stessa voce nei 25 paesi, destagionalizzata, non standardizzata
        salva("OLS_benchmark", "benchmark", NA_integer_,
              ols_prev(destag_ctrl(X_bench[[s]], e))$pred)

        # Bai e Wang, parte pre: PCR alle divisioni con k fisso
        p <- pca$divisioni
        bw <- ols_prev(p$u[, 1:k_bai_wang, drop = FALSE] * sqrt(e))$pred
        salva("BaiWang_pre", "divisioni", k_bai_wang, bw)

        # PCR e FarmTreat ai gruppi, k = 1..cv_k_max
        p   <- pca$gruppi
        Uid <- p$Z                           # residui idiosincratici, aggiornati con k
        for (k in 1:cv_k_max) {
          Uid <- Uid - p$d[k] * tcrossprod(p$u[, k], p$v[, k])
          r   <- ols_prev(p$u[, 1:k, drop = FALSE] * sqrt(e))
          salva("PCR", "gruppi", k, r$pred)
          la  <- lasso_bic(Uid[1:o, , drop = FALSE], r$res, Uid[tf, , drop = FALSE],
                           standardize = standardizza)
          salva("FarmTreat", "gruppi", k, r$pred + la$pred)
          lasso[[length(lasso) + 1]] <- data.table(
            origine = i, data_origine = date[o], serie = s, k = k, versione = versione,
            lambda = la$lambda, n_selezionate = length(la$sel),
            serie_selezionate = paste(la$sel, collapse = ";"))
        }

        # Bai e Ng tall-wide (divisioni, k = k_bai_wang), senza e con ristima.
        # Per CP111 gennaio 2017, se cade nella stima, e' una cella mancante.
        bn <- bai_ng(pca$divisioni, y, o, tf, standardizza,
                     salta = if (s == "CP111") which(imp17[1:o]) else integer(0),
                     D = D)
        salva("BaiNg_tw", "divisioni", k_bai_wang, bn$tw)
        salva("BaiNg_ristima", "divisioni", k_bai_wang, bn$ristima)
        diag_bn[[length(diag_bn) + 1]] <- data.table(
          origine = i, data_origine = date[o], serie = s, versione = versione, bn$diag,
          diff_proiezione_bw = max(abs(bn$proiezione - bw)))
      }
      if (i %% 10 == 0 || i == length(origini))
        cat(sprintf("  %s: origine %d/%d (%s) - %s\n", versione, i, length(origini),
                    format(date[o]), format(Sys.time() - t_ini, digits = 3)))
    }
    list(previsioni = rbindlist(prev), lasso = rbindlist(lasso), diag = rbindlist(diag_bn))
  }

  ris  <- lapply(c(TRUE, FALSE), cv_versione)
  prev <- rbindlist(lapply(ris, `[[`, "previsioni"))
  las  <- rbindlist(lapply(ris, `[[`, "lasso"))
  dbn  <- rbindlist(lapply(ris, `[[`, "diag"))
  setorder(prev, origine, serie, versione, metodo, k, h)

  # Per il controllo 6: le previsioni gia' presenti nel file precedente (se c'e')
  file_prev <- file.path(out_dir, "previsioni_cv.rds")
  prev_vecchie <- if (file.exists(file_prev)) as.data.table(readRDS(file_prev)) else NULL

  saveRDS(prev, file_prev)
  saveRDS(las,  file.path(out_dir, "lasso_selezione_cv.rds"))
  fwrite(copy(prev)[, `:=`(previsto = round(previsto, 6), vero = round(vero, 6))],
         file.path(out_dir, "previsioni_cv.csv.gz"))
  fwrite(las, file.path(out_dir, "lasso_selezione_cv.csv"))
  setorder(dbn, serie, versione, origine)
  fwrite(copy(dbn)[, diff_proiezione_bw := NULL], file.path(out_dir, "diagnostica_bai_ng.csv"))

  # Figura: 2a correlazione canonica tra fattori tall e wide, per origine
  dir.create(file.path(out_dir, "figure"), showWarnings = FALSE)
  png(file.path(out_dir, "figure", "bai_ng_correlazione_canonica.png"), width = 1600, height = 650, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
  for (s in serie_hr) {
    plot(range(dbn$data_origine), c(0, 1), type = "n", xlab = "forecast origin",
         ylab = "2nd canonical correlation", main = paste0(s, ": tall vs wide factors, pre-origin"))
    for (v in c("std", "nostd")) {
      d <- dbn[serie == s & versione == v]
      lines(d$data_origine, d$cc2, type = "o", pch = 16, cex = 0.5, lwd = 1.5,
            col = if (v == "std") "#1f5fa8" else "#c0392b")
    }
    abline(v = as.Date("2018-07-01"), lty = 2, col = "grey40")
    legend("bottomleft", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"),
           lwd = 1.5, pch = 16, bty = "n")
  }
  invisible(dev.off())

  # --- Controlli ------------------------------------------------------------------
  sink(file.path(out_dir, "controlli_cv.txt"), split = TRUE)
  cat("=== Controlli di 07_cv_previsioni.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")
  cat("Righe:", nrow(prev), "- attese:",
      length(origini) * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max), "\n")
  cat("Metodi:", paste(prev[, .N, by = metodo][, paste0(metodo, " (", N, ")")], collapse = ", "), "\n\n")

  cat("2. Date delle origini\n")
  o1 <- prev[origine == 1]; o61 <- prev[origine == length(origini)]
  cat("   prima origine: stima ", format(sample_start), " - ", format(o1$data_origine[1]),
      ", previsione ", format(min(o1$mese)), " - ", format(max(o1$mese)), "\n", sep = "")
  cat("   ultima origine: stima ", format(sample_start), " - ", format(o61$data_origine[1]),
      ", previsione ", format(min(o61$mese)), " - ", format(max(o61$mese)), "\n", sep = "")
  ok2 <- o1$data_origine[1] == as.Date("2014-12-01") && min(o1$mese) == as.Date("2015-01-01") &&
         max(o1$mese) == as.Date("2017-12-01") && o61$data_origine[1] == as.Date("2019-12-01") &&
         min(o61$mese) == as.Date("2020-01-01") && max(o61$mese) == as.Date("2022-12-01") &&
         max(prev$mese) <= last_pre
  cat("   esito:", if (ok2) "OK" else "NON SUPERATO", "\n\n")

  confronta <- function(met) {
    w <- dcast(prev[metodo == met], origine + serie + k + h ~ versione, value.var = "previsto")
    w[, .(max_diff_abs = max(abs(std - nostd))), by = serie]
  }
  cat("3. OLS benchmark: differenza massima tra le previsioni std e nostd\n")
  d3 <- confronta("OLS_benchmark"); print(d3, row.names = FALSE)
  ok3 <- all(d3$max_diff_abs < 1e-10)
  cat("   esito:", if (ok3) "OK (identiche)" else "NON SUPERATO", "\n\n")

  cat("4. PCR, FarmTreat, Bai e Wang pre e Bai e Ng: differenza massima tra std e nostd\n")
  d4 <- rbindlist(lapply(c("PCR", "FarmTreat", "BaiWang_pre", "BaiNg_tw", "BaiNg_ristima"), function(m)
    confronta(m)[, metodo := m]))
  print(d4, row.names = FALSE)
  ok4 <- all(d4$max_diff_abs > 1e-6)
  cat("   esito:", if (ok4) "OK (diverse)" else "NON SUPERATO", "\n")
  cat("   Contributo del lasso (FarmTreat - PCR), media del valore assoluto:\n")
  ft <- merge(prev[metodo == "FarmTreat"], prev[metodo == "PCR", .(origine, serie, k, versione, h, pcr = previsto)],
              by = c("origine", "serie", "k", "versione", "h"))
  print(dcast(ft[, .(contributo = mean(abs(previsto - pcr))), by = .(serie, versione)],
              serie ~ versione, value.var = "contributo"), row.names = FALSE, digits = 3)
  cat("   Origini con almeno una serie selezionata dal lasso (k = 14):\n")
  print(dcast(las[k == 14, .(quota = mean(n_selezionate > 0)), by = .(serie, versione)],
              serie ~ versione, value.var = "quota"), row.names = FALSE, digits = 3)
  cat("\n")

  cat("5. RMSE sul livello (somma degli errori mensili), TOTAL, k = 14, std\n")
  cat("   riferimento v2.8: PCR = FarmTreat 0,24 / 0,41 / 0,90 a h = 1 / 12 / 36\n")
  prev[, err_liv := cumsum(vero - previsto), by = .(origine, serie, metodo, k, versione)]
  rm5 <- prev[serie == "TOTAL" & versione == "std" & h %in% c(1, 12, 36) &
              (metodo %in% c("OLS_benchmark", "BaiWang_pre", "BaiNg_tw", "BaiNg_ristima") | k == 14),
              .(rmse = sqrt(mean(err_liv^2))), by = .(metodo, k, h)]
  print(dcast(rm5, metodo + k ~ paste0("h", h), value.var = "rmse"), row.names = FALSE, digits = 3)
  r14 <- rm5[metodo == "PCR" & k == 14]
  ok5 <- abs(r14[h == 12, rmse] - 0.41) < 0.05 && abs(r14[h == 36, rmse] - 0.90) < 0.10
  cat("   esito:", if (ok5) "OK (vicini alla v2.8)" else "DA GUARDARE", "\n\n")

  cat("6. Metodi gia' presenti nel file precedente: differenza massima con le nuove previsioni\n")
  if (is.null(prev_vecchie)) {
    ok6 <- NA
    cat("   nessun file precedente\n\n")
  } else {
    cv6 <- merge(prev_vecchie[, .(origine, serie, metodo, k, versione, h, previsto_vecchio = previsto, vero_vecchio = vero)],
                 prev[, .(origine, serie, metodo, k, versione, h, previsto, vero)],
                 by = c("origine", "serie", "metodo", "k", "versione", "h"))
    d6 <- cv6[, .(righe = .N, max_diff_previsto = max(abs(previsto - previsto_vecchio)),
                  max_diff_vero = max(abs(vero - vero_vecchio))), by = metodo]
    print(d6, row.names = FALSE)
    ok6 <- nrow(cv6) == nrow(prev_vecchie) && all(d6$max_diff_previsto == 0) && all(d6$max_diff_vero == 0)
    cat("   esito:", if (ok6) "OK (identiche)" else "NON SUPERATO", "\n\n")
  }

  cat("7. Bai e Ng, variante a proiezione (Croazia pre sui fattori tall) = Bai e Wang pre\n")
  d7 <- dbn[, .(max_diff_abs = max(diff_proiezione_bw)), by = .(serie, versione)]
  print(d7, row.names = FALSE, digits = 3)
  ok7 <- all(d7$max_diff_abs < 1e-10)
  cat("   esito:", if (ok7) "OK (coincide)" else "NON SUPERATO", "\n")
  cat("   Rotazione (media sulle origini; R2 non centrato, correlazioni canoniche tall-wide nel pre):\n")
  dbn[, periodo := fifelse(data_origine < as.Date("2018-07-01"), "fino a giu 2018", "da lug 2018")]
  print(dbn[, .(r2_f1 = mean(r2_f1), r2_f2 = mean(r2_f2), cc1 = mean(cc1), cc2 = mean(cc2), min_cc2 = min(cc2)),
            by = .(serie, versione, periodo)], row.names = FALSE, digits = 3)
  cat("   Distanza Bai e Ng - Bai e Wang pre, media del valore assoluto (pp al mese):\n")
  bn7 <- merge(prev[metodo %in% c("BaiNg_tw", "BaiNg_ristima")],
               prev[metodo == "BaiWang_pre", .(origine, serie, versione, h, bw = previsto)],
               by = c("origine", "serie", "versione", "h"))
  bn7[, periodo := fifelse(data_origine < as.Date("2018-07-01"), "fino a giu 2018", "da lug 2018")]
  print(dcast(bn7[, .(d = mean(abs(previsto - bw))), by = .(serie, versione, metodo, periodo)],
              serie + versione + metodo ~ periodo, value.var = "d"), row.names = FALSE, digits = 3)
  cat("\n")

  # Firewall: con i dati croati dopo l'origine sostituiti da numeri casuali, le
  # previsioni di Bai e Ng non cambiano (origini t = 130 e 160, come nel test a mano
  # fatto per gli altri metodi: gennaio 2017 nella previsione e nella stima)
  bai_ng_origine <- function(o, s, standardizza) {
    e  <- o + cv_horizon
    tf <- o + seq_len(cv_horizon)
    Z  <- scale(destag_ctrl(X_ctrl$divisioni, e), center = TRUE, scale = standardizza)
    sv <- svd(Z, nu = k_bai_wang, nv = k_bai_wang)
    p  <- list(Z = Z, u = sv$u, d = sv$d[1:k_bai_wang], v = sv$v)
    D  <- matrix(numeric(0), e, 0)
    if (s == "CP111" && any(imp17[1:o])) D <- cbind(imp17 = as.numeric(imp17[1:e]))
    bn <- bai_ng(p, hr_destag(s, o)[1:o], o, tf, standardizza,
                 salta = if (s == "CP111") which(imp17[1:o]) else integer(0), D = D)
    c(bn$tw, bn$ristima)
  }
  cat("8. Firewall di Bai e Ng: dati croati dopo l'origine sostituiti da numeri casuali\n")
  Y_vero <- Y_hr
  set.seed(2023)
  d8 <- rbindlist(lapply(c(130, 160), function(o) rbindlist(lapply(serie_hr, function(s)
    rbindlist(lapply(c(TRUE, FALSE), function(st) {
      Y_hr <<- Y_vero
      base <- bai_ng_origine(o, s, st)
      salvate <- prev[origine == match(o, origini) & serie == s & versione == (if (st) "std" else "nostd") &
                      metodo %in% c("BaiNg_tw", "BaiNg_ristima")][order(metodo == "BaiNg_ristima", h), previsto]
      Y_hr[(o + 1):TT, ] <<- matrix(rnorm((TT - o) * ncol(Y_hr), sd = 5), TT - o)
      casuale <- bai_ng_origine(o, s, st)
      Y_hr <<- Y_vero
      data.table(origine = format(date[o]), serie = s, versione = if (st) "std" else "nostd",
                 diff_con_salvate = max(abs(base - salvate)), diff_con_casuali = max(abs(base - casuale)))
    }))))))
  Y_hr <- Y_vero
  print(d8, row.names = FALSE)
  ok8 <- all(d8$diff_con_salvate < 1e-12) && all(d8$diff_con_casuali == 0)
  cat("   esito:", if (ok8) "OK (identiche)" else "NON SUPERATO", "\n\n")

  cat("Regola d'oro: ultimo mese (controlli o vero croato) toccato dalla CV =", format(max(prev$mese)),
      "(<= dicembre 2022)\n")
  cat("\nSintesi: 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4, "| 5 =", ok5, "| 6 =", ok6, "| 7 =", ok7,
      "| 8 =", ok8, "\n")
  sink()
}

# =====================================================================
# 08_cv_errori.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.4 (prima parte) della scaletta (memorandum v2.14, Sez. 10):
# dagli errori mensili delle previsioni della CV (script 07) all'errore sul
# livello dei prezzi e all'RMSE, origine per origine e in media.
#
#   1. Errore sul livello dopo h mesi = somma dei primi h errori mensili
#      (vero - previsto), dentro ogni origine x serie x metodo x k x versione.
#      Si tengono h = 1, 12, 36.
#   2. CP111 (ristoranti e bar): per ogni h si escludono le origini in cui
#      gennaio 2017 (IVA sulla ristorazione dal 13% al 25%) cade tra i primi h
#      mesi previsti (filtro sulla colonna mese).
#      Restano 60 / 49 / 36 origini a h = 1 / 12 / 36. TOTAL: sempre 61.
#   3. RMSE = radice della media sulle origini dell'errore al quadrato, e RMSE
#      relativo al benchmark OLS (stessa serie, versione e h): sotto 1 il
#      metodo batte il benchmark.
#   4. Figura: errore a h = 12 per origine (TOTAL, std).
#
# Perche' la somma degli errori mensili e' l'errore sul livello: le variazioni
# mensili sono 100 * Delta log P (script 03). Sommando le prime h variazioni
# si ottiene 100 * (log P_{o+h} - log P_o), cioe' di quanto e' salito il
# prezzo (in %, circa) dall'origine. Previsione e realta' partono dallo stesso
# livello P_o, quindi
#   somma(vero - previsto) = 100 * (log P_vero_{o+h} - log P_previsto_{o+h}),
# lo scarto percentuale tra il prezzo vero e quello previsto dopo h mesi. Le
# medie stagionali si cancellano: nel tornare dalla serie destagionalizzata al
# livello si riaggiungono uguali a vero e previsto. Un errore mensile piccolo
# ma sempre dello stesso segno pesa molto sul livello, ed e' quello che conta
# per l'effetto dell'euro sui prezzi.
#
# Input:  output/fase2_cv/previsioni_cv.csv.gz (script 07, formato in R/fase2_cv/README.md;
#         fread legge il .gz se e' installato R.utils)
# Output: output/fase2_cv/errori_cv.csv      (errori origine per origine)
#         output/fase2_cv/rmse_cv.csv        (RMSE e RMSE relativo)
#         output/fase2_cv/figure/errore_h12_per_origine.png
#         output/fase2_cv/controlli_errori_cv.txt (controlli del report)
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================
passo_08_cv_errori <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase2_cv")
  fig_dir <- file.path(out_dir, "figure")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  orizzonti <- c(1, 12, 36)
  mese_iva  <- as.IDate("2017-01-01")

  prev <- fread(file.path(out_dir, "previsioni_cv.csv.gz"))
  prev[, `:=`(data_origine = as.IDate(data_origine), mese = as.IDate(mese))]
  # Righe attese: 61 origini x 2 serie x 2 versioni x 36 mesi x (OLS, Bai e Wang,
  # 2 Bai e Ng, PCR e FarmTreat per k = 1..cv_k_max)
  righe_attese <- 61 * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max)
  stopifnot(nrow(prev) == righe_attese, !anyNA(prev$previsto), !anyNA(prev$vero))

  # --- 1-2. Errore sul livello e filtro di gennaio 2017 ------------------------
  chiave <- c("origine", "data_origine", "serie", "metodo", "pannello", "k", "versione")
  setorderv(prev, c(chiave, "h"))
  prev[, `:=`(err_liv = cumsum(vero - previsto),
              # TRUE da quando gennaio 2017 e' entrato tra i mesi previsti
              iva_2017 = cumsum(mese == mese_iva) > 0),
       by = chiave]

  err <- prev[h %in% orizzonti, c(chiave, "h", "mese", "err_liv", "iva_2017"), with = FALSE]
  setnames(err, "mese", "mese_h")
  # Per TOTAL gennaio 2017 non e' un problema: si tiene sempre
  err[, usata := serie == "TOTAL" | !iva_2017]
  fwrite(copy(err)[, err_liv := round(err_liv, 6)], file.path(out_dir, "errori_cv.csv"))

  # --- 3. RMSE e RMSE relativo al benchmark --------------------------------------
  rmse <- err[usata == TRUE, .(n_origini = .N, rmse = sqrt(mean(err_liv^2))),
              by = .(serie, metodo, pannello, k, versione, h)]
  bench <- rmse[metodo == "OLS_benchmark", .(serie, versione, h, rmse_bench = rmse)]
  rmse <- merge(rmse, bench, by = c("serie", "versione", "h"))
  rmse[, rmse_rel := rmse / rmse_bench][, rmse_bench := NULL]
  setcolorder(rmse, c("serie", "metodo", "pannello", "k", "versione", "h"))
  setorder(rmse, serie, versione, metodo, k, h)
  fwrite(copy(rmse)[, `:=`(rmse = round(rmse, 6), rmse_rel = round(rmse_rel, 6))],
         file.path(out_dir, "rmse_cv.csv"))

  # --- 4. Figura: errore a h = 12 per origine (TOTAL, std) -----------------------
  fig <- err[serie == "TOTAL" & versione == "std" & h == 12 &
             (metodo %in% c("OLS_benchmark", "BaiWang_pre") | (metodo == "PCR" & k == 14))]
  metodi_fig <- c(OLS_benchmark = "#7f7f7f", BaiWang_pre = "#c0392b", PCR = "#1f5fa8")
  etichette  <- c("OLS benchmark", "Bai-Wang pre (divisions, k = 2)", "PCR (groups, k = 14)")
  png(file.path(fig_dir, "errore_h12_per_origine.png"), width = 1600, height = 800, res = 160)
  par(mar = c(4, 4, 3, 1))
  plot(range(fig$data_origine), range(fig$err_liv), type = "n", xlab = "forecast origin",
       ylab = "error on the price level (pp)",
       main = "TOTAL, standardised: 12-month error by origin (actual - forecast)")
  abline(h = 0, col = "grey40")
  for (m in names(metodi_fig)) {
    f <- fig[metodo == m][order(data_origine)]
    lines(f$data_origine, f$err_liv, type = "o", pch = 16, cex = 0.6, col = metodi_fig[m], lwd = 1.5)
  }
  legend("topleft", etichette, col = metodi_fig, lwd = 1.5, pch = 16, bty = "n")
  invisible(dev.off())

  # --- Controlli -------------------------------------------------------------------
  sink(file.path(out_dir, "controlli_errori_cv.txt"), split = TRUE)
  cat("=== Controlli di 08_cv_errori.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

  cat("1. Origini usate per serie e h (attese: TOTAL 61/61/61, CP111 60/49/36)\n")
  n_or <- err[usata == TRUE, .(n = uniqueN(origine)), by = .(serie, h)]
  print(dcast(n_or, serie ~ paste0("h", h), value.var = "n"), row.names = FALSE)
  ok1 <- identical(n_or[serie == "TOTAL"][order(h), n], c(61L, 61L, 61L)) &&
         identical(n_or[serie == "CP111"][order(h), n], c(60L, 49L, 36L)) &&
         all(rmse[serie == "CP111", n_origini] == c(60, 49, 36)[match(rmse[serie == "CP111", h], orizzonti)])
  cat("   esito:", if (ok1) "OK" else "NON SUPERATO", "\n\n")

  cat("2. CP111: nessun errore usato contiene gennaio 2017 nei primi h mesi\n")
  esclusi <- err[serie == "CP111" & usata == FALSE, .(prima = min(data_origine), ultima = max(data_origine)), by = h]
  print(esclusi, row.names = FALSE)
  ok2 <- !any(err[usata == TRUE & serie == "CP111", iva_2017]) &&
         all(esclusi$ultima == as.IDate("2016-12-01"))
  cat("   esito:", if (ok2) "OK" else "NON SUPERATO", "\n\n")

  cat("3. RMSE sul livello, versione std, confronto con il memorandum v2.14\n")
  attesi <- rbind(
    data.table(serie = "TOTAL", metodo = "OLS_benchmark", k = NA_integer_, h = orizzonti, atteso = c(0.26, 0.92, 3.93)),
    data.table(serie = "TOTAL", metodo = "BaiWang_pre",   k = 2L,  h = orizzonti, atteso = c(0.23, 1.06, 4.07)),
    data.table(serie = "TOTAL", metodo = "PCR",           k = 14L, h = orizzonti, atteso = c(0.24, 0.41, 0.90)),
    data.table(serie = "CP111", metodo = "OLS_benchmark", k = NA_integer_, h = orizzonti, atteso = c(0.37, 1.19, 2.15)),
    data.table(serie = "CP111", metodo = "BaiWang_pre",   k = 2L,  h = orizzonti, atteso = c(0.34, 1.15, 3.91)),
    data.table(serie = "CP111", metodo = "PCR",           k = 14L, h = orizzonti, atteso = c(0.33, 1.24, 2.71)))
  conf <- merge(attesi, rmse[versione == "std", .(serie, metodo, k, h, rmse, rmse_rel)],
                by = c("serie", "metodo", "k", "h"), all.x = TRUE, sort = FALSE)
  conf[, ok := !is.na(rmse) & abs(round(rmse, 2) - atteso) < 1e-9]
  print(conf[, .(serie, metodo, k, h, rmse = round(rmse, 3), atteso, rmse_rel = round(rmse_rel, 3), ok)],
        row.names = FALSE)
  ok3 <- all(conf$ok)
  cat("   esito:", if (ok3) "OK (tutti uguali alla seconda cifra decimale)" else "NON SUPERATO", "\n\n")

  cat("4. RMSE relativo del benchmark = 1\n")
  ok4 <- all(abs(rmse[metodo == "OLS_benchmark", rmse_rel] - 1) < 1e-12)
  cat("   esito:", if (ok4) "OK" else "NON SUPERATO", "\n\n")

  cat("Sintesi: 1 =", ok1, "| 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4, "\n")
  sink()

  if (!ok3) stop("Gli RMSE non tornano con il memorandum v2.14: vedi controlli_errori_cv.txt")
  stopifnot(ok1, ok2, ok4)
}

# =====================================================================
# 10_scelta_k.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.5 della scaletta: scelta del numero di fattori k per PCR e
# FarmTreat (gruppi). Regola approvata (memorandum v2.12, Sez. 5.6):
#   k = quello con l'RMSE sul livello piu' basso per TOTAL a h = 12, scelto
#   separatamente nella versione std e in quella nostd con la stessa regola.
#   CP111 usa lo stesso k e non entra nella scelta.
# Se PCR e FarmTreat danno k diversi lo script NON sceglie (k_scelto vuoto):
# e' una decisione di gruppo.
# Robustezze: k scelto - 1 e + 1 (in std: FarmTreat con k = 13 e 15).
#
# Input:  output/fase2_cv/rmse_cv.csv   (script 08)
# Output: output/fase2_cv/scelta_k.csv  (curve, k scelto e robustezze)
#         output/fase2_cv/figure/scelta_k_TOTAL.png
# Va lanciato dopo lo script 08 e prima dello script 09, che legge il k scelto.
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================
passo_10_scelta_k <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase2_cv")
  fig_dir <- file.path(out_dir, "figure")
  dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

  h_scelta <- 12
  metodi_k <- c("PCR", "FarmTreat")

  r <- fread(file.path(out_dir, "rmse_cv.csv"))[metodo %in% metodi_k]
  stopifnot(setequal(unique(r$k), 1:cv_k_max))

  # --- Tabella larga: una riga per versione x metodo x k --------------------------
  larga <- dcast(r, versione + metodo + k ~ paste0("rmse_", serie, "_h", h),
                 value.var = "rmse")
  rel   <- dcast(r[serie == "TOTAL"], versione + metodo + k ~ paste0("rel_TOTAL_h", h),
                 value.var = "rmse_rel")
  larga <- merge(larga, rel, by = c("versione", "metodo", "k"))

  # --- Scelta: minimo dell'RMSE di TOTAL a h = 12 ---------------------------------
  col_scelta <- paste0("rmse_TOTAL_h", h_scelta)
  larga[, `:=`(minimo = min(get(col_scelta)), k_minimo = k[which.min(get(col_scelta))]),
        by = .(versione, metodo)]
  larga[, distanza_dal_minimo_pct := 100 * (get(col_scelta) / minimo - 1)]
  k_min <- unique(larga[, .(versione, metodo, k_minimo)])
  k_uguale <- k_min[, .(uguale = uniqueN(k_minimo) == 1, k = k_minimo[1]), by = versione]
  larga <- merge(larga, k_uguale[, .(versione, k_scelto = fifelse(uguale, k, NA_integer_))],
                 by = "versione")
  larga[, ruolo := fcase(!is.na(k_scelto) & k == k_scelto, "scelto",
                         !is.na(k_scelto) & abs(k - k_scelto) == 1, "robustezza",
                         default = "")]
  larga[, minimo := NULL]
  larga[, versione := factor(versione, c("std", "nostd"))]
  larga[, metodo := factor(metodo, metodi_k)]
  setorder(larga, versione, metodo, k)
  setcolorder(larga, c("versione", "metodo", "k", "ruolo", "k_scelto", "k_minimo",
                       "distanza_dal_minimo_pct", "rmse_TOTAL_h1", "rmse_TOTAL_h12", "rmse_TOTAL_h36",
                       "rel_TOTAL_h1", "rel_TOTAL_h12", "rel_TOTAL_h36",
                       "rmse_CP111_h1", "rmse_CP111_h12", "rmse_CP111_h36"))
  num_col <- names(larga)[sapply(larga, is.numeric) & !names(larga) %in% c("k", "k_scelto", "k_minimo")]
  fwrite(copy(larga)[, (num_col) := lapply(.SD, round, 4), .SDcols = num_col],
         file.path(out_dir, "scelta_k.csv"))

  # --- Figura: RMSE di TOTAL al variare di k ------------------------------------------
  col_met <- c(PCR = "#1f5fa8", FarmTreat = "#c0392b")
  png(file.path(fig_dir, "scelta_k_TOTAL.png"), width = 1600, height = 1500, res = 160)
  par(mfrow = c(3, 2), mar = c(4, 4, 3, 1))
  for (hh in c(12, 1, 36)) for (v in c("std", "nostd")) {
    d   <- larga[versione == v]
    col <- paste0("rmse_TOTAL_h", hh)
    plot(range(d$k), range(d[[col]]), type = "n", xlab = "k (number of factors)",
         ylab = "RMSE on the price level (pp)",
         main = paste0("TOTAL, h = ", hh, ", ", if (v == "std") "standardised" else "non-standardised"))
    for (m in metodi_k) lines(d[metodo == m, k], d[metodo == m][[col]], type = "o", pch = 16,
                              cex = 0.5, lwd = 1.5, col = col_met[m], lty = if (m == "PCR") 1 else 2)
    ks <- d$k_scelto[1]
    if (!is.na(ks)) abline(v = ks, col = "grey30", lty = 2)
    abline(v = 20, col = "grey70", lty = 3)
    if (hh == 12) legend("topright", c("PCR", "FarmTreat", if (!is.na(ks)) paste0("chosen k = ", ks), "old grid end (20)"),
           col = c(col_met, "grey30", "grey70"), lty = c(1, 2, 2, 3), pch = c(16, 16, NA, NA),
           lwd = 1.5, bty = "n", cex = 0.8)
  }
  invisible(dev.off())

  # --- Sintesi ------------------------------------------------------------------------
  cat("Scelta di k (minimo dell'RMSE di TOTAL a h = 12):\n")
  print(dcast(k_min, versione ~ metodo, value.var = "k_minimo"), row.names = FALSE)
  for (v in c("std", "nostd")) {
    if (k_uguale[versione == v, !uguale])
      cat("ATTENZIONE: versione", v, "- PCR e FarmTreat danno k diversi: nessuna scelta (decisione di gruppo)\n")
    if (k_uguale[versione == v, k] == cv_k_max)
      cat("ATTENZIONE: versione", v, "- il minimo e' sul bordo della griglia (cv_k_max =", cv_k_max, ")\n")
  }
  cat("k entro il 5% del minimo (TOTAL, h = 12):\n")
  print(larga[distanza_dal_minimo_pct <= 5, .(k_vicini = paste(k, collapse = ", ")), by = .(versione, metodo)],
        row.names = FALSE)
}

# =====================================================================
# 09_tabella_cv.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.4 (seconda parte): la tabella finale della CV nel formato
# della Tabella 24 del memorandum v2.14 (tab:cvschema), una per TOTAL e una
# per CP111.
#   righe:   benchmark OLS; Bai e Wang pre (divisioni, k = 2); PCR e FarmTreat
#            (gruppi, k scelto dalla CV nello step 2.5, script 10: ogni versione
#            usa il proprio k, letto da output/fase2_cv/scelta_k.csv);
#            Bai e Ng tall-wide; Bai e Ng con ristima (divisioni, k = 2)
#   colonne: h = 1, 12, 36, versione std e nostd
#   celle:   RMSE sul livello per il benchmark, RMSE relativo al benchmark per
#            gli altri metodi; tra parentesi l'errore medio (vero - previsto,
#            punti percentuali: positivo = il metodo sottostima i prezzi)
# Due campioni: tutte le origini e solo le origini fino a giugno 2018 (prima
# che il blocco tall di Bai e Ng contenga l'inflazione 2021-2022; vedi
# docs/fase2_cv/controlli_07_cv_previsioni.md, sezione Bai e Ng).
# CP111 senza le finestre con gennaio 2017 (colonna usata di errori_cv.csv).
#
# Input:  output/fase2_cv/errori_cv.csv   (script 08)
#         output/fase2_cv/scelta_k.csv    (script 10, da lanciare prima di questo)
#         output/fase2_cv/rmse_cv.csv     (script 08, solo per il controllo)
# Output: output/fase2_cv/tabelle/tabella_cv.csv          (celle come nella tabella)
#         output/fase2_cv/tabelle/tabella_cv_numeri.csv   (RMSE, relativo, errore medio)
#         output/fase2_cv/tabelle/tabella_cv_<serie>[_fino_giu2018].tex
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================
passo_09_tabella_cv <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase2_cv")
  tab_dir <- file.path(out_dir, "tabelle")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

  # k di PCR e FarmTreat: quello scelto dallo script 10, uno per versione
  k_cv <- unique(fread(file.path(out_dir, "scelta_k.csv"))[, .(versione, k_scelto)])
  if (anyNA(k_cv$k_scelto) || nrow(k_cv) != 2)
    stop("scelta_k.csv non ha un k scelto per ogni versione (PCR e FarmTreat diversi?): decisione di gruppo")
  k_di <- setNames(k_cv$k_scelto, k_cv$versione)
  fine_sotto    <- as.IDate("2018-06-01")   # ultima origine del sottocampione
  metodi <- data.table(
    metodo = c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat", "BaiNg_tw", "BaiNg_ristima"),
    etichetta = c("Benchmark OLS", "Bai e Wang pre",
                  "PCR, $k$ della CV", "FarmTreat, $k$ della CV",
                  "Bai e Ng tall-wide", "Bai e Ng con ristima"))

  err <- fread(file.path(out_dir, "errori_cv.csv"))
  err[, data_origine := as.IDate(data_origine)]
  err <- err[usata == TRUE & metodo %in% metodi$metodo &
             (!metodo %in% c("PCR", "FarmTreat") | k == k_di[versione])]

  # --- RMSE, relativo ed errore medio per campione ---------------------------------
  calcola <- function(e, campione) {
    r <- e[, .(n_origini = .N, rmse = sqrt(mean(err_liv^2)), errore_medio = mean(err_liv)),
           by = .(serie, metodo, k, versione, h)]
    b <- r[metodo == "OLS_benchmark", .(serie, versione, h, rmse_bench = rmse)]
    r <- merge(r, b, by = c("serie", "versione", "h"))
    r[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL, campione = campione)]
    r
  }
  num <- rbind(calcola(err, "tutte"), calcola(err[data_origine <= fine_sotto], "fino_giu2018"))
  num[, metodo := factor(metodo, metodi$metodo)]
  num[, versione := factor(versione, c("std", "nostd"))]
  setorder(num, campione, serie, metodo, versione, h)
  setcolorder(num, c("campione", "serie", "metodo", "k", "versione", "h", "n_origini"))
  fwrite(copy(num)[, `:=`(rmse = round(rmse, 4), rmse_rel = round(rmse_rel, 4),
                          errore_medio = round(errore_medio, 4))],
         file.path(tab_dir, "tabella_cv_numeri.csv"))

  # --- Celle: "0,45 (+0,84)" ---------------------------------------------------------
  virgola <- function(x, segno = FALSE) {
    s <- formatC(abs(x), format = "f", digits = 2, decimal.mark = ",")
    if (!segno) return(s)
    ifelse(round(x, 2) < 0, paste0("-", s), paste0("+", s))
  }
  num[, valore := fifelse(metodo == "OLS_benchmark", rmse, rmse_rel)]
  num[, cella := paste0(virgola(valore), " (", virgola(errore_medio, TRUE), ")")]
  num[, colonna := paste0(versione, "_h", h)]
  larga <- dcast(num, campione + serie + metodo ~ colonna, value.var = "cella")
  setcolorder(larga, c("campione", "serie", "metodo",
                       paste0(rep(c("std", "nostd"), each = 3), "_h", c(1, 12, 36))))
  setorder(larga, campione, serie, metodo)
  fwrite(larga, file.path(tab_dir, "tabella_cv.csv"))

  # --- LaTeX (booktabs, come le tabelle del memorandum) --------------------------------
  cella_tex <- function(x) gsub("\\(-", "($-$", x)
  scrivi_tex <- function(s, camp) {
    t <- num[serie == s & campione == camp]
    n <- t[metodo == "OLS_benchmark" & versione == "std"][order(h), n_origini]
    riga <- function(m) {
      v <- t[metodo == m][order(versione, h), cella_tex(cella)]
      if (m == "OLS_benchmark") v <- c(v[1:3], "\\multicolumn{3}{c}{(uguale)}")
      paste(c(metodi[metodo == m, etichetta], v), collapse = " & ")
    }
    nome_camp <- if (camp == "tutte") "tutte le origini" else "solo le origini fino a giugno 2018"
    tex <- c(
      "\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
      "\\begin{tabular}{lcccccc}", "\\toprule",
      " & \\multicolumn{3}{c}{Standardizzato (principale)} & \\multicolumn{3}{c}{Non standardizzato} \\\\",
      "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
      "Metodo & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
      paste0(sapply(metodi$metodo, riga), " \\\\"),
      "\\bottomrule", "\\end{tabular}",
      paste0("\\caption{CV della Fase 2, \\texttt{", s, "}, ", nome_camp, " (",
             paste(n, collapse = ", "), " origini a $h = 1, 12, 36$",
             if (s == "CP111") ", senza le finestre che contengono gennaio 2017" else "",
             "). Bai e Wang pre e Bai e Ng alle divisioni con $k = 2$, PCR e FarmTreat ai gruppi. ",
             "Benchmark: RMSE sul livello dei prezzi (punti percentuali); altri metodi: RMSE ",
             "relativo al benchmark (sotto 1 il metodo lo batte). Tra parentesi l'errore medio sul ",
             "livello, osservato meno previsto (positivo: il metodo sottostima i prezzi). $k$ di PCR e ",
             "FarmTreat scelto dalla CV (RMSE di \\texttt{TOTAL} a $h = 12$): $k = ", k_di[["std"]],
             "$ nella versione standardizzata, $k = ", k_di[["nostd"]], "$ in quella non standardizzata.}"),
      paste0("\\label{tab:cv-", tolower(s), if (camp == "tutte") "" else "-fino2018", "}"),
      "\\end{table}")
    f <- paste0("tabella_cv_", s, if (camp == "tutte") "" else "_fino_giu2018", ".tex")
    writeLines(tex, file.path(tab_dir, f))
  }
  for (s in c("TOTAL", "CP111")) for (camp in c("tutte", "fino_giu2018")) scrivi_tex(s, camp)

  # --- Controlli ----------------------------------------------------------------------
  # 1. tutte le origini: stessi RMSE di rmse_cv.csv (script 08)
  r08 <- fread(file.path(out_dir, "rmse_cv.csv"))
  c1 <- merge(num[campione == "tutte", .(serie, metodo = as.character(metodo),
                                         versione = as.character(versione), h, rmse, rmse_rel)],
              r08[, .(serie, metodo, versione, h, k, rmse08 = rmse, rel08 = rmse_rel)],
              by = c("serie", "metodo", "versione", "h"))[
                is.na(k) | fifelse(metodo %in% c("PCR", "FarmTreat"), k == k_di[versione], k == k_bai_wang)]
  ok1 <- nrow(c1) == 72 && max(abs(c1$rmse - c1$rmse08)) < 1e-5 && max(abs(c1$rmse_rel - c1$rel08)) < 1e-5
  # 2. origini usate (TOTAL 61 / 43; CP111 60, 49, 36 / 42, 31, 18)
  n_att <- data.table(campione = rep(c("tutte", "fino_giu2018"), each = 6),
                      serie = rep(rep(c("TOTAL", "CP111"), each = 3), 2), h = rep(c(1, 12, 36), 4),
                      atteso = c(61, 61, 61, 60, 49, 36, 43, 43, 43, 42, 31, 18))
  c2 <- merge(unique(num[, .(campione, serie, h, n_origini)]), n_att, by = c("campione", "serie", "h"))
  ok2 <- nrow(c2) == 12 && all(c2$n_origini == c2$atteso)
  # 3. benchmark uguale nelle due versioni
  c3 <- dcast(num[metodo == "OLS_benchmark"], campione + serie + h ~ versione, value.var = "rmse")
  ok3 <- all(abs(c3$std - c3$nostd) < 1e-12)
  cat("Controlli 09: 1 (= rmse_cv.csv) =", ok1, "| 2 (origini) =", ok2, "| 3 (benchmark std = nostd) =", ok3, "\n")
  stopifnot(ok1, ok2, ok3)
}

# =====================================================================
# 11_lasso_mde.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.6 della scaletta, con i k scelti nello step 2.5 (script 10:
# k = 14 nella versione std, k = 21 nella nostd, per PCR e FarmTreat).
#
#   1. Lasso di FarmTreat (TOTAL e CP111, std e nostd, al k scelto):
#      - in quante origini su 61 seleziona almeno una serie;
#      - quali serie e con quale frequenza, con nome leggibile (paese + gruppo
#        ECOICOP v2 in italiano);
#      - quanto la previsione di FarmTreat si discosta da quella della PCR:
#        in media al mese e sul livello (somma dei primi h mesi) a h = 12 e 36.
#        Si usano tutte le 61 origini anche per CP111: e' una differenza tra
#        due previsioni, non un errore, e gennaio 2017 non la tocca.
#   2. Effetto minimo rilevabile (MDE) = 2,8 x RMSE sul livello (potenza 80%,
#      test bilaterale al 5%: 1,96 + 0,84 = 2,8), per ogni metodo, serie e
#      h = 1, 12, 36 (impatto, dicembre 2023, dicembre 2025). Versione std nel
#      testo, nostd in appendice. Per Bai e Ng due RMSE affiancati, senza
#      scegliere: (a) tutte le origini; (b) solo le origini fino a giugno 2018,
#      dove la PCA tall e quella wide vedono gli stessi fattori.
#      Solo RMSE della CV (dati pre-euro): nessun dato croato dopo il 2022.
#
# Input:  output/fase2_cv/lasso_selezione_cv.csv, previsioni_cv.rds   (script 07)
#         output/fase2_cv/rmse_cv.csv, errori_cv.csv                  (script 08)
#         output/fase2_cv/scelta_k.csv                                (script 10)
# Output: output/fase2_cv/tabelle/lasso_sintesi.csv     (origini con selezione, FarmTreat - PCR)
#         output/fase2_cv/tabelle/lasso_serie.csv       (serie selezionate e frequenza)
#         output/fase2_cv/tabelle/mde.csv               (MDE, tutte le versioni e i campioni)
#         output/fase2_cv/tabelle/mde_std.tex, mde_nostd.tex, lasso_serie_std.tex
# Da eseguire dalla cartella principale del progetto, dopo 07, 08 e 10.
# =====================================================================
passo_11_lasso_mde <- function() {
  library(data.table)

  out_dir <- file.path(path_output, "fase2_cv")
  tab_dir <- file.path(out_dir, "tabelle")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

  z_mde      <- 2.8                         # 1,96 + 0,84
  fine_sotto <- as.IDate("2018-06-01")      # ultima origine del sottocampione di Bai e Ng
  n_origini  <- 61

  k_cv <- unique(fread(file.path(out_dir, "scelta_k.csv"))[, .(versione, k_scelto)])
  stopifnot(nrow(k_cv) == 2, !anyNA(k_cv$k_scelto))
  k_di <- setNames(k_cv$k_scelto, k_cv$versione)

  # --- Nomi leggibili ---------------------------------------------------------------
  # Paesi del donor pool (codici Eurostat) e gruppi ECOICOP v2 (COICOP 2018, base
  # 2025 = 100) usati nel pannello dei gruppi, in italiano. Per le voci selezionate
  # dal lasso (voci_en) si riporta anche il nome ufficiale inglese, verificato il
  # 28 ottobre 2026; il nome diventa "Paese, Official name (italiano)".
  paesi <- c(AT = "Austria", BE = "Belgio", CY = "Cipro", CZ = "Cechia", DE = "Germania",
             DK = "Danimarca", EE = "Estonia", EL = "Grecia", ES = "Spagna", FI = "Finlandia",
             FR = "Francia", HU = "Ungheria", IE = "Irlanda", IT = "Italia", LT = "Lituania",
             LU = "Lussemburgo", LV = "Lettonia", MT = "Malta", NL = "Paesi Bassi", PL = "Polonia",
             PT = "Portogallo", RO = "Romania", SE = "Svezia", SI = "Slovenia", SK = "Slovacchia")
  stopifnot(setequal(names(paesi), donor_countries))
  voci <- c(
    CP011 = "prodotti alimentari", CP012 = "bevande analcoliche",
    CP013 = "servizi di lavorazione di prodotti alimentari",
    CP021 = "bevande alcoliche", CP023 = "tabacco",
    CP031 = "abbigliamento", CP032 = "calzature",
    CP041 = "affitti effettivi dell'abitazione", CP043 = "manutenzione, riparazione e sicurezza dell'abitazione",
    CP044 = "acqua e altri servizi per l'abitazione", CP045 = "energia elettrica, gas e altri combustibili",
    CP051 = "mobili, arredi e tappeti", CP052 = "tessili per la casa", CP053 = "elettrodomestici",
    CP054 = "cristalleria, stoviglie e utensili per la casa", CP055 = "utensili e attrezzature per casa e giardino",
    CP056 = "beni e servizi per la manutenzione ordinaria della casa",
    CP061 = "medicinali e prodotti sanitari", CP062 = "servizi sanitari ambulatoriali",
    CP063 = "servizi ospedalieri", CP064 = "altri servizi sanitari",
    CP071 = "acquisto di mezzi di trasporto", CP072 = "esercizio dei mezzi di trasporto personali",
    CP073 = "servizi di trasporto passeggeri", CP074 = "servizi di trasporto merci",
    CP081 = "apparecchi per l'informazione e la comunicazione", CP082 = "software (esclusi i giochi)",
    CP083 = "servizi di informazione e comunicazione",
    CP091 = "beni durevoli per la ricreazione", CP092 = "altri beni ricreativi",
    CP093 = "prodotti per il giardinaggio e animali domestici", CP094 = "servizi ricreativi e sportivi",
    CP095 = "beni culturali", CP096 = "servizi culturali", CP097 = "giornali, libri e cancelleria",
    CP098 = "pacchetti vacanza",
    CP101 = "istruzione prescolare e primaria", CP102 = "istruzione secondaria",
    CP103 = "istruzione post-secondaria non terziaria", CP104 = "istruzione terziaria",
    CP105 = "istruzione non definita per livello",
    CP111 = "ristoranti, bar, caffè e mense", CP112 = "servizi di alloggio",
    CP121 = "assicurazioni", CP122 = "servizi finanziari",
    CP131 = "cura della persona", CP132 = "altri effetti personali", CP133 = "protezione sociale",
    CP139 = "altri servizi")
  voci_pannello <- unique(sub("^[A-Z]{2}_", "",
    fread(file.path(path_processed, "supporto", "elenco_serie.csv"))[pannello == "gruppi", serie]))
  stopifnot(all(voci_pannello %in% names(voci)))
  voci_en <- c(
    CP023 = "Tobacco", CP055 = "Tools and equipment for house and garden",
    CP071 = "Purchase of vehicles", CP072 = "Operation of personal transport equipment",
    CP073 = "Passenger transport services", CP074 = "Transport services of goods",
    CP096 = "Cultural services", CP097 = "Newspapers, books and stationery",
    CP101 = "Early childhood and primary education", CP111 = "Food and beverage serving services",
    CP133 = "Social protection", CP139 = "Other services")
  nome_serie <- function(id) {
    v <- sub("^[A-Z]{2}_", "", id)
    paste0(paesi[sub("_.*", "", id)], ", ",
           fifelse(v %in% names(voci_en), paste0(voci_en[v], " (", voci[v], ")"), voci[v]))
  }

  # --- 1. Lasso di FarmTreat ----------------------------------------------------------
  las <- fread(file.path(out_dir, "lasso_selezione_cv.csv"))
  las <- las[k == k_di[versione]]
  stopifnot(nrow(las) == n_origini * 2 * 2)

  serie_sel <- las[n_selezionate > 0, .(id = unlist(strsplit(serie_selezionate, ";"))),
                   by = .(serie, versione, origine)]
  freq <- serie_sel[, .(origini = .N), by = .(serie, versione, id)]
  freq[, `:=`(quota_origini = origini / n_origini, nome = nome_serie(id), k = k_di[versione])]
  setorder(freq, serie, -versione, -origini, id)
  setcolorder(freq, c("serie", "versione", "k", "id", "nome", "origini", "quota_origini"))
  fwrite(copy(freq)[, quota_origini := round(quota_origini, 3)], file.path(tab_dir, "lasso_serie.csv"))

  # Differenza FarmTreat - PCR (previsioni a precisione piena)
  prev <- as.data.table(readRDS(file.path(out_dir, "previsioni_cv.rds")))
  prev <- prev[metodo %in% c("PCR", "FarmTreat") & k == k_di[versione]]
  dd <- dcast(prev, serie + versione + origine + h ~ metodo, value.var = "previsto")
  setorder(dd, serie, versione, origine, h)
  dd[, `:=`(d = FarmTreat - PCR), ][, d_liv := cumsum(d), by = .(serie, versione, origine)]
  diff_or <- dd[, .(media_abs_mese = mean(abs(d)), liv_h12 = d_liv[h == 12], liv_h36 = d_liv[h == 36]),
                by = .(serie, versione, origine)]
  diff_or <- merge(diff_or, las[, .(serie, versione, origine, n_selezionate)],
                   by = c("serie", "versione", "origine"))

  sintesi <- diff_or[, .(
    k = k_di[versione[1]],
    origini_con_selezione = sum(n_selezionate > 0),
    quota_origini = mean(n_selezionate > 0),
    serie_per_origine_min = if (any(n_selezionate > 0)) min(n_selezionate[n_selezionate > 0]) else 0L,
    serie_per_origine_max = max(n_selezionate),
    diff_media_abs_mese = mean(media_abs_mese),
    diff_media_abs_mese_se_selezione = if (any(n_selezionate > 0)) mean(media_abs_mese[n_selezionate > 0]) else 0,
    diff_liv_h12_media_abs = mean(abs(liv_h12)), diff_liv_h12_max_abs = max(abs(liv_h12)),
    diff_liv_h36_media_abs = mean(abs(liv_h36)), diff_liv_h36_max_abs = max(abs(liv_h36))),
    by = .(serie, versione)]
  setorder(sintesi, serie, -versione)
  col_dbl <- names(sintesi)[sapply(sintesi, is.double)]
  fwrite(copy(sintesi)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
         file.path(tab_dir, "lasso_sintesi.csv"))

  # --- 2. Effetto minimo rilevabile -----------------------------------------------------
  metodi <- data.table(
    metodo = c("OLS_benchmark", "FarmTreat", "PCR", "BaiWang_pre", "BaiNg_tw", "BaiNg_ristima"),
    specificazione = c("benchmark OLS", "FarmTreat, gruppi", "PCR, gruppi",
                       "Bai e Wang pre, divisioni, $k = 2$", "Bai e Ng tall-wide, divisioni, $k = 2$",
                       "Bai e Ng con ristima, divisioni, $k = 2$"))
  k_ok <- function(metodo, k, versione)
    fifelse(metodo %in% c("PCR", "FarmTreat"), k == k_di[versione],
            fifelse(metodo == "OLS_benchmark", is.na(k), k == k_bai_wang))

  rm_tutte <- fread(file.path(out_dir, "rmse_cv.csv"))[metodo %in% metodi$metodo]
  rm_tutte <- rm_tutte[k_ok(metodo, k, versione) %in% TRUE, .(serie, metodo, k, versione, h, n_origini, rmse)]
  rm_tutte[, campione := "tutte"]
  err <- fread(file.path(out_dir, "errori_cv.csv"))[usata == TRUE & metodo %in% metodi$metodo]
  err <- err[k_ok(metodo, k, versione) %in% TRUE & as.IDate(data_origine) <= fine_sotto]
  rm_sotto <- err[, .(n_origini = .N, rmse = sqrt(mean(err_liv^2))), by = .(serie, metodo, k, versione, h)]
  rm_sotto[, campione := "fino_giu2018"]
  mde <- rbind(rm_tutte, rm_sotto)
  mde[, `:=`(mde = z_mde * rmse, mde_al_mese = z_mde * rmse / h)]
  mde[, metodo := factor(metodo, metodi$metodo)]
  setorder(mde, versione, serie, campione, metodo, h)
  setcolorder(mde, c("versione", "serie", "metodo", "k", "campione", "h", "n_origini", "rmse", "mde", "mde_al_mese"))
  col_dbl <- c("rmse", "mde", "mde_al_mese")
  fwrite(copy(mde)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
         file.path(tab_dir, "mde.csv"))

  # --- Tabelle LaTeX ----------------------------------------------------------------------
  virgola <- function(x, d = 1) formatC(x, format = "f", digits = d, decimal.mark = ",")
  riga_mde <- function(v, s, m, camp, etichetta) {
    x <- mde[versione == v & serie == s & metodo == m & campione == camp][order(h)]
    paste0(etichetta, " & ", paste(virgola(x$mde), collapse = " & "), " \\\\")
  }
  scrivi_mde <- function(v) {
    kk <- k_di[[v]]
    corpo <- unlist(lapply(c("TOTAL", "CP111"), function(s) {
      nome_s <- paste0("\\texttt{", s, "}")
      c(riga_mde(v, s, "OLS_benchmark", "tutte", paste0(nome_s, " & benchmark OLS")),
        riga_mde(v, s, "FarmTreat", "tutte", paste0(" & FarmTreat, gruppi, $k = ", kk, "$")),
        riga_mde(v, s, "PCR", "tutte", paste0(" & PCR, gruppi, $k = ", kk, "$")),
        riga_mde(v, s, "BaiWang_pre", "tutte", " & Bai e Wang pre, divisioni, $k = 2$"),
        riga_mde(v, s, "BaiNg_tw", "tutte", " & Bai e Ng tall-wide (a)"),
        riga_mde(v, s, "BaiNg_tw", "fino_giu2018", " & Bai e Ng tall-wide (b)"),
        riga_mde(v, s, "BaiNg_ristima", "tutte", " & Bai e Ng con ristima (a)"),
        riga_mde(v, s, "BaiNg_ristima", "fino_giu2018", " & Bai e Ng con ristima (b)"),
        "\\midrule")
    }))
    tex <- c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
             "\\begin{tabular}{llccc}", "\\toprule",
             "Serie & Specificazione & Impatto ($h=1$) & Dic.~2023 ($h=12$) & Dic.~2025 ($h=36$) \\\\",
             "\\midrule", corpo,
             "\\multicolumn{2}{l}{Riferimento: Eurostat, \\texttt{TOTAL}} & 0,04--0,18 & \\multicolumn{2}{c}{BCE: $\\lesssim 0{,}4$ sull'inflazione annua} \\\\",
             "\\bottomrule", "\\end{tabular}",
             paste0("\\caption{Effetto minimo rilevabile, $2{,}8 \\times$ RMSE della CV (punti percentuali sul ",
                    "livello; potenza 80\\%, test al 5\\%), versione ",
                    if (v == "std") "standardizzata" else "non standardizzata (appendice)",
                    ". $k$ di PCR e FarmTreat scelto dalla CV; Bai e Ng alle divisioni con $k = 2$. \\texttt{CP111} con la stagionalità a due ",
                    "blocchi e senza le finestre che contengono gennaio 2017. Bai e Ng: (a) RMSE su tutte le ",
                    "61 origini; (b) solo sulle origini fino a giugno 2018 (43 per \\texttt{TOTAL}; 42, 31 e 18 ",
                    "per \\texttt{CP111}), dove i fattori del blocco alto e di quello largo coincidono.}"),
             paste0("\\label{tab:mde-", v, "}"), "\\end{table}")
    writeLines(tex, file.path(tab_dir, paste0("mde_", v, ".tex")))
  }
  for (v in c("std", "nostd")) scrivi_mde(v)

  # Serie selezionate dal lasso, versione std
  tex_las <- c("\\begin{table}[H]", "\\centering", "\\small", "\\begin{tabular}{l>{\\raggedright\\arraybackslash}p{10cm}r}", "\\toprule",
               "Serie croata & Serie selezionata dal lasso & Origini (su 61) \\\\", "\\midrule")
  for (s in c("TOTAL", "CP111")) {
    f <- freq[serie == s & versione == "std"]
    n_sel <- sintesi[serie == s & versione == "std", origini_con_selezione]
    tex_las <- c(tex_las, paste0("\\texttt{", s, "} & almeno una serie & ", n_sel, " \\\\"),
                 paste0(" & ", gsub("_", "\\\\_", f$id), ": ", f$nome, " & ", f$origini, " \\\\"), "\\midrule")
  }
  tex_las[length(tex_las)] <- "\\bottomrule"
  tex_las <- c(tex_las, "\\end{tabular}",
               paste0("\\caption{Serie selezionate dal lasso di FarmTreat nella CV, versione standardizzata, $k = ",
                      k_di[["std"]], "$: numero di origini (su 61) in cui ciascuna serie entra nel modello.}"),
               "\\label{tab:lasso-std}", "\\end{table}")
  writeLines(tex_las, file.path(tab_dir, "lasso_serie_std.tex"))

  # --- Controlli ----------------------------------------------------------------------------
  # 1. frequenze coerenti con n_selezionate
  ok1 <- all(merge(serie_sel[, .N, by = .(serie, versione, origine)],
                   las[n_selezionate > 0, .(serie, versione, origine, n_selezionate)])[, N == n_selezionate])
  # 2. MDE su tutte le origini = 2,8 x RMSE di rmse_cv.csv; origini del sottocampione attese
  ok2 <- nrow(mde[campione == "tutte"]) == 2 * 2 * 6 * 3 &&
         identical(sort(unique(mde[campione == "fino_giu2018" & serie == "TOTAL", n_origini])), 43L) &&
         identical(mde[campione == "fino_giu2018" & serie == "CP111" & metodo == "PCR" & versione == "std"][order(h), n_origini],
                   c(42L, 31L, 18L))
  # 3. FarmTreat = PCR + lasso: dove il lasso non seleziona nulla le due previsioni coincidono
  ok3 <- diff_or[n_selezionate == 0, max(media_abs_mese)] < 1e-10
  cat("Controlli 11: 1 (frequenze) =", ok1, "| 2 (MDE, origini) =", ok2,
      "| 3 (FarmTreat = PCR senza selezione) =", ok3, "\n")
  stopifnot(ok1, ok2, ok3)
}

# =====================================================================
# 12_stagionalita_cp111.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.7: confronto nella CV di tre stagionalita' per CP111, con
# tutti i metodi e i k scelti nello step 2.5 (14 std, 21 nostd). Serve alla
# decisione di gruppo in docs/scelte_cv.md; non cambia nessun file dello
# script 07.
#   due_blocchi    medie stagionali 2005-12 / dal 2013 (scelta attuale, v2.11)
#   un_set         un solo set di 12 medie su tutto il pre
#   un_set_gradino un solo set + gradino dal 2013 nella regressione (v2.8);
#                  il gradino vale 1 anche nei mesi previsti
# In tutte: gennaio 2017 escluso dalle medie e impulso nella regressione (o
# cella mancante per Bai e Ng), come nello script 07. Le definizioni sono
# quelle di R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R.
#
# Bai e Ng con il gradino (solo per questo confronto): Bai e Ng non ha
# regressori. Primo passo come per le covariate del paper: il coefficiente
# del gradino si stima nella regressione croata pre su costante, fattori tall,
# impulso e gradino (la stessa di Bai e Wang); si toglie dalla serie croata,
# si fa il tall-wide sul resto e lo si rimette nella previsione.
#
# Dati, origini e funzioni (hr_destag, destag_ctrl, lasso_bic, bai_ng, ...)
# si leggono dallo script 07, eseguendone solo la parte che precede il ciclo
# della CV. Controllo: la variante due_blocchi ritrova esattamente le
# previsioni di CP111 salvate dallo script 07.
#
# Input:  come lo script 07; output/fase2_cv/scelta_k.csv (script 10)
#         output/fase2_cv/previsioni_cv.rds (per il controllo)
# Output: output/fase2_cv/tabelle/stagionalita_cp111.csv, stagionalita_cp111.tex
# Da eseguire dalla cartella principale del progetto. Tempo: circa 2 minuti.
# =====================================================================
# --- Dati e funzioni dello script 07 (senza il ciclo della CV) -----------------
passo_12_stagionalita_cp111 <- function() {
  script07 <- corpo_passo("02_cross_validation.R", "passo_07_cv_previsioni")
  inizio_cv <- which(sapply(script07, function(x)
    is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("cv_versione"))))
  stopifnot(length(inizio_cv) == 1)
  for (x in script07[seq_len(inizio_cv - 1)]) eval(x, envir = environment())

  tab_dir <- file.path(out_dir, "tabelle")
  dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

  k_cv <- unique(fread(file.path(out_dir, "scelta_k.csv"))[, .(versione, k_scelto)])
  stopifnot(nrow(k_cv) == 2, !anyNA(k_cv$k_scelto))
  k_di <- setNames(k_cv$k_scelto, k_cv$versione)

  s       <- "CP111"
  varianti <- c("due_blocchi", "un_set", "un_set_gradino")
  gradino <- as.numeric(cal$anno >= 2013)

  # CP111 destagionalizzata con un solo set di 12 medie sui mesi 1..o (senza gennaio 2017)
  hr_destag_un_set <- function(o) {
    y   <- Y_hr[, s]
    est <- seq_len(TT) <= o & !imp17
    out <- y
    for (m in 1:12) out[mese == m] <- y[mese == m] - mean(y[mese == m & est])
    out
  }

  # --- CV di CP111 con le tre stagionalita' ------------------------------------------
  cv_cp111 <- function(standardizza) {
    versione <- if (standardizza) "std" else "nostd"
    kk  <- k_di[[versione]]
    out <- list()
    for (i in seq_along(origini)) {
      o  <- origini[i]
      e  <- o + cv_horizon
      tf <- o + seq_len(cv_horizon)
      pca <- Map(function(X, nk) {
        Z  <- scale(destag_ctrl(X, e), center = TRUE, scale = standardizza)
        sv <- svd(Z, nu = nk, nv = nk)
        list(Z = Z, u = sv$u, d = sv$d[1:nk], v = sv$v)
      }, X_ctrl, c(gruppi = cv_k_max, divisioni = k_bai_wang))
      Xb <- destag_ctrl(X_bench[[s]], e)
      # residui idiosincratici dei gruppi con kk fattori (stesso ordine di calcolo dello script 07)
      pg  <- pca$gruppi
      Uid <- pg$Z
      for (k in 1:kk) Uid <- Uid - pg$d[k] * tcrossprod(pg$u[, k], pg$v[, k])
      Fg <- pg$u[, 1:kk, drop = FALSE] * sqrt(e)
      pd <- pca$divisioni
      Fd <- pd$u[, 1:k_bai_wang, drop = FALSE] * sqrt(e)

      for (v in varianti) {
        y_all <- if (v == "due_blocchi") hr_destag(s, o) else hr_destag_un_set(o)
        y     <- y_all[1:o]
        D  <- matrix(numeric(0), e, 0)
        if (any(imp17[1:o])) D <- cbind(imp17 = as.numeric(imp17[1:e]))
        Df <- D
        if (ncol(D) > 0) Df[tf, ] <- 0
        G <- if (v == "un_set_gradino") cbind(gradino = gradino[1:e]) else matrix(numeric(0), e, 0)
        ols_prev <- function(R) {
          X  <- cbind(1, R, D, G)
          Xf <- cbind(1, R, Df, G)
          b  <- lm.fit(X[1:o, , drop = FALSE], y)$coefficients
          b[is.na(b)] <- 0
          list(pred = drop(Xf[tf, , drop = FALSE] %*% b),
               res  = y - drop(X[1:o, , drop = FALSE] %*% b), b = b)
        }
        r_pcr <- ols_prev(Fg)
        la    <- lasso_bic(Uid[1:o, , drop = FALSE], r_pcr$res, Uid[tf, , drop = FALSE],
                           standardize = standardizza)
        r_bw  <- ols_prev(Fd)
        salta <- which(imp17[1:o])
        if (ncol(G) > 0) {
          g_coef <- r_bw$b[["gradino"]]                 # primo passo: gradino stimato come in Bai e Wang
          bn <- bai_ng(pd, y - g_coef * G[1:o, 1], o, tf, standardizza, salta = salta, D = D)
          bn$tw      <- bn$tw + g_coef * G[tf, 1]
          bn$ristima <- bn$ristima + g_coef * G[tf, 1]
        } else {
          bn <- bai_ng(pd, y, o, tf, standardizza, salta = salta, D = D)
        }
        prev <- list(OLS_benchmark = ols_prev(Xb)$pred, BaiWang_pre = r_bw$pred,
                     PCR = r_pcr$pred, FarmTreat = r_pcr$pred + la$pred,
                     BaiNg_tw = bn$tw, BaiNg_ristima = bn$ristima)
        for (m in names(prev))
          out[[length(out) + 1]] <- data.table(
            variante = v, versione = versione, origine = i, data_origine = date[o], metodo = m,
            k = if (m %in% c("PCR", "FarmTreat")) kk else if (m == "OLS_benchmark") NA_integer_ else k_bai_wang,
            h = seq_len(cv_horizon), mese = date[tf], previsto = prev[[m]], vero = y_all[tf])
      }
    }
    rbindlist(out)
  }
  t_ini <- Sys.time()
  p <- rbindlist(lapply(c(TRUE, FALSE), cv_cp111))
  cat("CV di CP111 con tre stagionalita':", format(Sys.time() - t_ini, digits = 3), "\n")

  # --- Errore sul livello e RMSE (come lo script 08) ------------------------------------
  setorder(p, variante, versione, metodo, origine, h)
  p[, `:=`(err_liv = cumsum(vero - previsto), iva_2017 = cumsum(mese == as.Date("2017-01-01")) > 0),
    by = .(variante, versione, metodo, origine)]
  e <- p[h %in% c(1, 12, 36) & !iva_2017]
  rm <- e[, .(n_origini = .N, rmse = sqrt(mean(err_liv^2)), errore_medio = mean(err_liv)),
          by = .(variante, versione, metodo, k, h)]
  rm <- merge(rm, rm[metodo == "OLS_benchmark", .(variante, versione, h, rmse_bench = rmse)],
              by = c("variante", "versione", "h"))
  rm[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL)]
  rm[, `:=`(variante = factor(variante, varianti), versione = factor(versione, c("std", "nostd")),
            metodo = factor(metodo, c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat",
                                      "BaiNg_tw", "BaiNg_ristima")))]
  setorder(rm, versione, variante, metodo, h)
  setcolorder(rm, c("versione", "variante", "metodo", "k", "h", "n_origini"))
  col_dbl <- c("rmse", "errore_medio", "rmse_rel")
  fwrite(copy(rm)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
         file.path(tab_dir, "stagionalita_cp111.csv"))

  # --- Tabella LaTeX: RMSE (relativo al benchmark per gli altri metodi), std e nostd -------
  virgola <- function(x) formatC(x, format = "f", digits = 2, decimal.mark = ",")
  etichette <- c(due_blocchi = "due blocchi (v2.11, attuale)", un_set = "un set di medie",
                 un_set_gradino = "un set + gradino 2013 (v2.8)")
  metodi_et <- c(OLS_benchmark = "benchmark OLS (RMSE)", BaiWang_pre = "Bai e Wang pre",
                 PCR = "PCR", FarmTreat = "FarmTreat", BaiNg_tw = "Bai e Ng tall-wide",
                 BaiNg_ristima = "Bai e Ng con ristima")
  righe <- unlist(lapply(varianti, function(v) {
    c(sapply(names(metodi_et), function(m) {
      x <- rm[variante == v & metodo == m][order(versione, h)]
      val <- if (m == "OLS_benchmark") x$rmse else x$rmse_rel
      paste0(if (m == "OLS_benchmark") etichette[[v]] else "", " & ", metodi_et[[m]], " & ",
             paste(virgola(val), collapse = " & "), " \\\\")
    }), "\\midrule")
  }))
  righe[length(righe)] <- "\\bottomrule"
  tex <- c("\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
           "\\begin{tabular}{llcccccc}", "\\toprule",
           " & & \\multicolumn{3}{c}{Standardizzato} & \\multicolumn{3}{c}{Non standardizzato} \\\\",
           "\\cmidrule(lr){3-5}\\cmidrule(lr){6-8}",
           "Stagionalità & Metodo & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
           righe, "\\end{tabular}",
           paste0("\\caption{\\texttt{CP111}: CV della Fase 2 con tre stagionalità, senza le finestre che ",
                  "contengono gennaio 2017 (60, 49 e 36 origini). Benchmark: RMSE sul livello dei prezzi ",
                  "(punti percentuali); altri metodi: RMSE relativo al benchmark della stessa stagionalità. ",
                  "PCR e FarmTreat ai gruppi con $k = ", k_di[["std"]], "$ (standardizzato) e $k = ",
                  k_di[["nostd"]], "$ (non standardizzato); Bai e Wang e Bai e Ng alle divisioni con $k = 2$.}"),
           "\\label{tab:stagionalita-cp111}", "\\end{table}")
  writeLines(tex, file.path(tab_dir, "stagionalita_cp111.tex"))

  # --- Controlli ---------------------------------------------------------------------------
  # 1. due_blocchi = previsioni di CP111 dello script 07 (tutti i metodi, k scelti)
  p07 <- as.data.table(readRDS(file.path(out_dir, "previsioni_cv.rds")))[serie == s]
  p07 <- p07[!metodo %in% c("PCR", "FarmTreat") | k == k_di[versione]]
  c1 <- merge(p[variante == "due_blocchi", .(versione, origine, metodo, h, previsto, vero)],
              p07[, .(versione, origine, metodo, h, p07 = previsto, v07 = vero)],
              by = c("versione", "origine", "metodo", "h"))
  ok1 <- nrow(c1) == 2 * 61 * 6 * 36 && max(abs(c1$previsto - c1$p07)) < 1e-10 && max(abs(c1$vero - c1$v07)) == 0
  # 2. un_set e un_set_gradino, versione std: numeri della Tabella 25 del memorandum v2.14
  att <- data.table(variante = rep(c("un_set", "un_set_gradino"), each = 9),
                    metodo = rep(rep(c("OLS_benchmark", "BaiWang_pre", "PCR"), each = 3), 2),
                    h = rep(c(1, 12, 36), 6),
                    atteso = c(0.37, 1.21, 2.07, 0.33, 1.01, 2.89, 0.32, 1.12, 2.30,
                               0.37, 1.31, 2.19, 0.33, 1.09, 2.27, 0.32, 1.02, 2.02))
  c2 <- merge(att, rm[versione == "std", .(variante = as.character(variante), metodo = as.character(metodo), h, rmse)],
              by = c("variante", "metodo", "h"))
  ok2 <- nrow(c2) == 18 && all(abs(round(c2$rmse, 2) - c2$atteso) < 1e-9)
  # 3. origini usate 60 / 49 / 36
  ok3 <- all(rm[, n_origini] == c(60, 49, 36)[match(rm$h, c(1, 12, 36))])
  cat("Controlli 12: 1 (due blocchi = script 07) =", ok1, "| 2 (= memorandum, Tabella 25) =", ok2,
      "| 3 (origini) =", ok3, "\n")
  if (!ok2) print(c2[abs(round(rmse, 2) - atteso) > 1e-9])
  stopifnot(ok1, ok2, ok3)
}

# --- Esecuzione dei passi, in ordine --------------------------------------
esegui_passo(passo_07_cv_previsioni)
esegui_passo(passo_08_cv_errori)
esegui_passo(passo_10_scelta_k)
esegui_passo(passo_09_tabella_cv)
esegui_passo(passo_11_lasso_mde)
esegui_passo(passo_12_stagionalita_cp111)
