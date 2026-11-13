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
# Da eseguire dalla cartella principale del progetto. Tempo: circa 3,5 minuti.
# =====================================================================

library(data.table)
library(glmnet)
source("R/config.R")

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

# Figura: 2a correlazione canonica tra fattori tall e wide, per origine. Linea
# orizzontale: soglia 1/sqrt(2) = 0,71 della regola per la stima finale
# (docs/scelte_cv.md, sezione 2); linea verticale: luglio 2018.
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
  abline(h = 1 / sqrt(2), lty = 3, lwd = 1.5, col = "grey20")
  legend("bottomleft", c("standardised", "non-standardised", "threshold 0.71 (decision rule)"),
         col = c("#1f5fa8", "#c0392b", "grey20"), lwd = 1.5, lty = c(1, 1, 3), pch = c(16, 16, NA),
         bty = "n")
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
