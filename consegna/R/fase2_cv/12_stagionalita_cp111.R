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
script07 <- parse("R/fase2_cv/07_cv_previsioni.R", keep.source = FALSE)
inizio_cv <- which(sapply(script07, function(x)
  is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("cv_versione"))))
stopifnot(length(inizio_cv) == 1)
for (x in script07[seq_len(inizio_cv - 1)]) eval(x, envir = globalenv())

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
