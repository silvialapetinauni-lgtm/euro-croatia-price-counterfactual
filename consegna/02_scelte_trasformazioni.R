# =========================================================================
# 02_scelte_trasformazioni.R
# Fase 1 - Verifiche che hanno deciso le trasformazioni
#
# Ogni passo e' una funzione (passo_XX_...) con, sopra, la descrizione di cosa
# fa, dei suoi input e dei suoi output. In fondo al file i passi vengono
# eseguiti in ordine. Da lanciare dalla cartella principale della consegna,
# dopo i file delle fasi precedenti:  Rscript 02_scelte_trasformazioni.R
# I percorsi citati nelle descrizioni (R/fase.../NN_nome.R) sono i nomi
# originali dei passi, ora funzioni di questo file.
# =========================================================================

source("00_setup.R")

# =====================================================================
# 04_confronto_livelli.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Confronto tra due livelli di aggregazione ECOICOP per i CONTROLLI:
#   - gruppi    (es. CP011), 1.113 serie
#   - divisioni (es. CP01),    325 serie
# suggerito dal Prof. Barigozzi (ottobre 2026). Gli esiti croati restano
# sempre TOTAL e CP111 (ristoranti e bar, livello gruppo).
#
# Cosa fa (stesso ordine della discussione del 14-15 ottobre):
#   0. costruisce i due pannelli di controllo (serie complete dic 2004 - dic 2025)
#   1. variabilità delle serie (prima della standardizzazione)
#   2. autovalori, varianza spiegata, salto tra autovalori, k di Bai e Ng e di
#      Ahn e Horenstein
#   3. forza dei primi 5 fattori (su quante serie, paesi e voci caricano)
#   4. correlazione dei residui "a blocchi" (stesso paese, stessa divisione)
#   5. cross-validation rolling (61 origini, come la v2.8 del memorandum):
#      benchmark OLS, PCR (= modello pre di Bai e Wang), FarmTreat
#   6. stabilità dei caricamenti dei controlli (correlazione generalizzata)
#
# Usa SOLO i controlli e, per la Croazia, SOLO il pre-trattamento:
# nessuna informazione croata successiva a dicembre 2022.
#
# Input:   data/raw/hicp_minr_I25.rds   (scaricato da R/fase1_dati/01_download_hicp.R)
# Output:  output/fase1_scelte_trasformazioni/livelli/*.csv
#          output/fase1_scelte_trasformazioni/livelli/sintesi.txt
#          output/fase1_scelte_trasformazioni/livelli/livelli_scree.png
#
# Prima volta: install.packages(c("data.table", "glmnet"))
# Da eseguire dalla cartella principale del progetto (come gli altri script).
# Tempo indicativo: 5-10 minuti (la parte lunga è il lasso di FarmTreat).
# =====================================================================
passo_04_confronto_livelli <- function() {
  library(data.table)
  library(glmnet)

  out_dir <- "output/fase1_scelte_trasformazioni/livelli"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  dir.create("output/fase1_scelte_trasformazioni/livelli", recursive = TRUE, showWarnings = FALSE)

  # --- Parametri (dal memorandum v2.9) ---------------------------------
  ue27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
             "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
  donor <- setdiff(ue27, c("HR", "BG"))      # 25 paesi di controllo

  serie_hr  <- c("TOTAL", "CP111")
  dic04     <- as.Date("2004-12-01")
  fine_pre  <- as.Date("2022-12-01")
  fine_post <- as.Date("2025-12-01")

  k_max      <- 15                     # come bai_ng_kmax in config.R
  cv_init    <- 120                    # mesi della prima finestra di stima
  cv_h       <- 36                     # orizzonte = T1
  H          <- c(1, 12, 36)           # orizzonti riportati
  k_farmtreat <- c(1, 2, 3, 5, 10, 14, 15)   # k su cui si stima anche FarmTreat
  fai_farmtreat <- TRUE                # FALSE per un giro veloce (solo PCR e benchmark)
  soglia_regola <- 0.05                # regola proposta: divisioni se l'RMSE a h = 12
                                       # non peggiora più del 5% (da approvare in gruppo)

  # --- 0. Pannelli -------------------------------------------------------
  cat("Carico i dati...\n")
  h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
  h[, values := as.numeric(values)]
  h[, time := as.Date(paste0(time, "-01"))]
  h <- h[geo %in% c(donor, "HR") & time >= dic04 & time <= fine_post]
  h[, livello := fcase(coicop18 == "TOTAL",            "totale",
                       grepl("^CP[0-9]{2}$", coicop18), "divisione",
                       grepl("^CP[0-9]{3}$", coicop18), "gruppo",
                       default = NA_character_)]
  h <- h[!is.na(livello)]
  h[, id := paste(geo, coicop18, sep = "_")]
  stopifnot(h[, .N, by = .(id, time)][, all(N == 1)])

  mesi_liv <- seq(dic04, fine_post, by = "month")           # 253 livelli -> 252 variazioni
  comp <- h[, .(completa = .N == length(mesi_liv) && all(!is.na(values) & values > 0)),
            by = .(id, geo, coicop18, livello)]

  ctrl <- list(
    divisione = comp[completa & geo %in% donor & livello == "divisione", id],
    gruppo    = comp[completa & geo %in% donor & livello == "gruppo",    id])
  id_hr <- paste0("HR_", serie_hr)
  stopifnot(all(comp[id %in% id_hr, completa]))
  bench_ids <- lapply(setNames(serie_hr, serie_hr), function(s)
    comp[completa & geo %in% donor & coicop18 == s, id])
  cat("Controlli completi: divisioni =", length(ctrl$divisione),
      "- gruppi =", length(ctrl$gruppo), "(attesi 325 e 1.113)\n")

  tutte <- unique(c(unlist(ctrl), id_hr, unlist(bench_ids)))
  w <- dcast(h[id %in% tutte], time ~ id, value.var = "values")
  setorder(w, time)
  L <- as.matrix(w[, ..tutte])
  infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
  date <- w$time[-1]
  TT   <- nrow(infl)
  T0   <- sum(date <= fine_pre)
  mese <- as.integer(format(date, "%m"))
  anno <- as.integer(format(date, "%Y"))
  stopifnot(TT == 252, T0 == 216, !anyNA(infl))

  # Quanti gruppi per divisione (controllo di coerenza tra i due livelli)
  gr <- unique(sub("^[A-Z]{2}_", "", ctrl$gruppo))
  dv <- unique(sub("^[A-Z]{2}_", "", ctrl$divisione))
  struttura <- data.table(divisione = dv,
                          n_gruppi = sapply(dv, function(d) sum(startsWith(gr, d))))
  fwrite(struttura, file.path(out_dir, "0_gruppi_per_divisione.csv"))

  # --- Funzioni ------------------------------------------------------------
  # Toglie la media di ogni mese di calendario, calcolata sulle righe 'use'
  destag <- function(X, use) {
    X <- as.matrix(X)
    for (m in 1:12) {
      sel <- mese == m
      mu  <- colMeans(X[use & sel, , drop = FALSE])
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, mu)
    }
    X
  }

  iva_t <- which(date == as.Date("2017-01-01"))   # IVA sulla ristorazione (CP111)

  # Serie croata destagionalizzata con le medie dei soli primi 'o' mesi (stima):
  # TOTAL con il break del 2013; CP111 senza gennaio 2017 (IVA). Come 03_prepara_dati.R
  hr_y <- function(s, o) {
    y   <- infl[, paste0("HR_", s)]
    est <- seq_len(TT) <= o
    fuori <- if (s == "CP111") seq_len(TT) == iva_t else rep(FALSE, TT)
    out <- y
    regimi <- if (s == "TOTAL") list(anno < 2013, anno >= 2013) else list(rep(TRUE, TT))
    for (reg in regimi) for (m in 1:12) {
      ss <- reg & mese == m
      out[ss] <- y[ss] - mean(y[ss & est & !fuori])
    }
    out
  }

  # Dummy delle regressioni croate: per CP111 gradino dal 2013 e impulso gennaio 2017
  dummies <- function(s) {
    if (s == "CP111") cbind(gradino = as.numeric(anno >= 2013),
                            iva2017 = as.numeric(seq_len(TT) == iva_t))
    else matrix(0, TT, 0)
  }

  ols_pred <- function(X, y, o, e) {
    b <- lm.fit(X[1:o, , drop = FALSE], y[1:o])$coefficients
    b[is.na(b)] <- 0
    list(pred = drop(X[(o + 1):e, , drop = FALSE] %*% b),
         res  = drop(y[1:o] - X[1:o, , drop = FALSE] %*% b))
  }

  # Lasso con penalità scelta dal BIC (come FarmTreat); per evitare il BIC
  # degenere vicino all'interpolazione si considerano solo modelli con df <= n/4
  lasso_bic <- function(Xe, ye, Xf) {
    fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100)
    n   <- length(ye)
    rss <- (1 - fit$dev.ratio) * fit$nulldev
    bic <- n * log(rss / n) + fit$df * log(n)
    bic[fit$df > n / 4] <- Inf
    j <- which.min(bic)
    list(pred = drop(predict(fit, Xf, s = fit$lambda[j])), df = fit$df[j])
  }

  gen_corr <- function(L1, L2)   # correlazione generalizzata (Pelger e Xiong, 2022): tra 0 e k
    sum(diag(solve(crossprod(L1), crossprod(L1, L2)) %*% solve(crossprod(L2), crossprod(L2, L1))))

  # --- 1-4 e 6. Diagnostiche strutturali ---------------------------------
  variab <- autov <- criteri <- forza <- residui <- stabil <- list()
  png("output/fase1_scelte_trasformazioni/livelli/livelli_scree.png", width = 1000, height = 450)
  par(mfrow = c(1, 2))

  for (l in names(ctrl)) {
    ids <- ctrl[[l]]; N <- length(ids)
    Xd  <- destag(infl[, ids], rep(TRUE, TT))        # controlli: medie su tutto il campione
    sdv <- apply(Xd, 2, sd)
    q   <- quantile(sdv, c(.1, .5, .9))
    variab[[l]] <- data.table(livello = l, N = N, sd_p10 = q[1], sd_p50 = q[2], sd_p90 = q[3],
                              p90_su_p10 = q[3] / q[1], max_su_min = max(sdv) / min(sdv),
                              top10 = paste(names(sort(sdv, decreasing = TRUE))[1:10], collapse = " "))

    Z  <- scale(Xd)
    sv <- svd(Z, nu = k_max, nv = k_max)
    ev <- sv$d^2 / (TT - 1)
    autov[[l]] <- data.table(livello = l, k = 1:8, autovalore_su_N = ev[1:8] / N,
                             quota_cumulata = cumsum(ev)[1:8] / sum(ev),
                             rapporto_k_k1 = ev[1:8] / ev[2:9])
    Vk   <- sapply(0:k_max, function(k) sum(sv$d[(k + 1):length(sv$d)]^2) / (N * TT))
    icp2 <- log(Vk) + (0:k_max) * (N + TT) / (N * TT) * log(min(N, TT))
    criteri[[l]] <- data.table(livello = l, k_bai_ng_icp2 = which.min(icp2) - 1,
                               k_ahn_horenstein = which.max(ev[1:k_max] / ev[2:(k_max + 1)]))
    plot(ev[1:20] / sum(ev), type = "b", pch = 19, xlab = "componente", ylab = "quota di varianza",
         main = paste0("Controlli: ", l, " (N = ", N, ")"))

    # 3. forza dei fattori: R2 di ogni serie sul solo fattore j
    ctry <- sub("_.*", "", ids); voce <- sub("^[A-Z]{2}_", "", ids)
    Fj <- sv$u[, 1:5] * sqrt(TT)
    r2 <- cor(Fj, Z)^2
    forza[[l]] <- rbindlist(lapply(1:5, function(j) {
      r <- r2[j, ]; sel <- r > 0.05
      pc <- tapply(r, ctry, sum); pv <- tapply(r, voce, sum)
      data.table(livello = l, fattore = j, serie_r2_sopra_005 = sum(sel), quota_serie = mean(sel),
                 paesi = length(unique(ctry[sel])),
                 paese_top = names(which.max(pc)), quota_paese_top = max(pc) / sum(r),
                 voce_top = names(which.max(pv)), quota_voce_top = max(pv) / sum(r))
    }))

    # 4. residui a blocchi
    stesso_paese <- outer(ctry, ctry, "==")
    divi <- substr(voce, 1, 4); stessa_div <- outer(divi, divi, "==")
    residui[[l]] <- rbindlist(lapply(c(3, 4), function(k) {
      E <- Z - sv$u[, 1:k] %*% diag(sv$d[1:k], nrow = k) %*% t(sv$v[, 1:k])
      C <- abs(cor(E)); diag(C) <- NA
      d <- data.table(livello = l, k = k,
                      stesso_paese = mean(C[stesso_paese], na.rm = TRUE),
                      paesi_diversi = mean(C[!stesso_paese], na.rm = TRUE))
      if (l == "gruppo") d[, `:=`(
        stesso_paese_stessa_div   = mean(C[stesso_paese & stessa_div], na.rm = TRUE),
        stesso_paese_div_diversa  = mean(C[stesso_paese & !stessa_div], na.rm = TRUE),
        paesi_diversi_stessa_div  = mean(C[!stesso_paese & stessa_div], na.rm = TRUE))]
      d
    }), fill = TRUE)

    # 6. stabilità dei caricamenti (descrittiva). Confronto di riferimento:
    #    2005-2012 contro 2013-2020 (quanto cambiano "di solito")
    carichi <- function(righe, k) { sv2 <- svd(scale(Xd[righe, ]), nu = 0, nv = k)
                                    sv2$v %*% diag(sv2$d[1:k], nrow = k) }
    periodi <- list(
      riferimento_2005_12_vs_2013_20 = list(anno <= 2012, anno >= 2013 & anno <= 2020),
      pre_2005_20_vs_2021_25         = list(anno <= 2020, anno >= 2021))
    stabil[[l]] <- rbindlist(lapply(names(periodi), function(p) rbindlist(lapply(c(1, 3, 5), function(k)
      data.table(livello = l, confronto = p, k = k,
                 corr_generalizzata = gen_corr(carichi(periodi[[p]][[1]], k),
                                               carichi(periodi[[p]][[2]], k)))))))
  }
  dev.off()

  fwrite(rbindlist(variab),  file.path(out_dir, "1_variabilita.csv"))
  fwrite(rbindlist(autov),   file.path(out_dir, "2_autovalori.csv"))
  fwrite(rbindlist(criteri), file.path(out_dir, "2_criteri_k.csv"))
  fwrite(rbindlist(forza),   file.path(out_dir, "3_forza_fattori.csv"))
  fwrite(rbindlist(residui, fill = TRUE), file.path(out_dir, "4_residui_blocchi.csv"))
  fwrite(rbindlist(stabil),  file.path(out_dir, "6_stabilita_caricamenti.csv"))
  cat("Diagnostiche strutturali salvate.\n")

  # --- 5. Cross-validation rolling ------------------------------------------
  # Origine o = numero di mesi di stima (120, ..., 180): stima su 1..o, previsione su o+1..o+36.
  # Controlli: destagionalizzati, standardizzati e fattori stimati fino a o+36 (come la stima finale).
  # Croazia: tutto ricalcolato solo su 1..o. Errore sul livello dei prezzi = somma degli errori mensili.
  origini <- cv_init:(T0 - cv_h)
  righe <- list()
  for (l in names(ctrl)) {
    Xraw <- infl[, ctrl[[l]]]
    for (o in origini) {
      e   <- o + cv_h
      use <- seq_len(TT) <= e
      Z   <- scale(destag(Xraw, use)[1:e, ])
      sv  <- svd(Z, nu = k_max, nv = k_max)
      for (s in serie_hr) {
        y  <- hr_y(s, o)[1:e]
        Dw <- dummies(s)[1:e, , drop = FALSE]
        if (s == "CP111" && iva_t > o) Dw <- Dw[, "gradino", drop = FALSE]  # impulso non stimabile
        iva_h <- sapply(H, function(hh) s == "CP111" && iva_t > o && iva_t <= o + hh)
        salva <- function(metodo, k, pred, df = NA_real_) {
          err <- cumsum(y[(o + 1):e] - pred)[H]
          righe[[length(righe) + 1]] <<- data.table(livello = l, serie = s, metodo = metodo, k = k,
                                                    origine = o, h = H, errore = err,
                                                    finestra_iva = iva_h, df_lasso = df)
        }
        # benchmark: la stessa serie negli altri paesi, OLS
        B  <- destag(infl[, bench_ids[[s]]], use)[1:e, ]
        salva("benchmark", 0, ols_pred(cbind(1, B, Dw), y, o, e)$pred)
        for (k in 1:k_max) {
          Fk  <- sv$u[, 1:k, drop = FALSE] * sqrt(e)
          fit <- ols_pred(cbind(1, Fk, Dw), y, o, e)
          salva("PCR", k, fit$pred)
          if (fai_farmtreat && k %in% k_farmtreat) {
            Uid <- Z - sv$u[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], nrow = k) %*%
                       t(sv$v[, 1:k, drop = FALSE])
            lb  <- lasso_bic(Uid[1:o, ], fit$res, Uid[(o + 1):e, ])
            salva("FarmTreat", k, fit$pred + lb$pred, lb$df)
          }
        }
      }
    }
    cat("CV completata per il livello:", l, "\n")
  }
  cv <- rbindlist(righe)
  fwrite(cv, file.path(out_dir, "5_cv_errori.csv"))

  # RMSE (per CP111 si escludono le finestre che contengono gennaio 2017, aumento dell'IVA)
  rmse <- cv[finestra_iva == FALSE,
             .(rmse = sqrt(mean(errore^2)), distorsione = mean(errore),
               n_origini = .N, df_lasso_medio = mean(df_lasso)),
             by = .(livello, serie, metodo, k, h)]
  bench <- rmse[metodo == "benchmark", .(livello, serie, h, rmse_bench = rmse)]
  rmse <- merge(rmse, bench, by = c("livello", "serie", "h"))
  rmse[, rmse_relativo := rmse / rmse_bench]
  rmse[, effetto_minimo_rilevabile := 2.8 * rmse]
  setorder(rmse, livello, serie, metodo, k, h)
  fwrite(rmse, file.path(out_dir, "5_cv_rmse.csv"))

  # Regola per k (memorandum v2.8): media degli RMSE di TOTAL e CP111 a h = 12, PCR
  scelta <- rmse[metodo == "PCR" & h == 12, .(media_h12 = mean(rmse)), by = .(livello, k)]
  k_cv <- scelta[, .SD[which.min(media_h12)], by = livello]
  fwrite(scelta, file.path(out_dir, "5_scelta_k.csv"))

  # --- Sintesi -----------------------------------------------------------
  cr <- rbindlist(criteri)
  k_bw <- cr[, .(livello, k_bw = pmin(k_bai_ng_icp2, 5))]       # Bai e Wang: tetto k <= 5
  sint <- function(l, met, kk) rmse[livello == l & metodo == met & k == kk,
                                    .(serie, h, rmse = round(rmse, 2))]
  sink(file.path(out_dir, "sintesi.txt"), split = TRUE)
  cat("=== CONFRONTO GRUPPI - DIVISIONI (controlli) ===\n\n")
  print(rbindlist(variab)[, .(livello, N, sd_p50 = round(sd_p50, 2),
                              p90_su_p10 = round(p90_su_p10, 1), max_su_min = round(max_su_min, 1))])
  cat("\nAutovalori (primi 5):\n"); print(rbindlist(autov)[k <= 5], digits = 3)
  cat("\nCriteri per k:\n"); print(cr)
  cat("\nForza dei fattori:\n"); print(rbindlist(forza), digits = 2)
  cat("\nResidui a blocchi (|corr| medio):\n"); print(rbindlist(residui, fill = TRUE), digits = 3)
  cat("\nStabilità dei caricamenti (correlazione generalizzata, max = k):\n")
  print(rbindlist(stabil), digits = 2)
  cat("\nk scelto dalla CV (regola v2.8):\n"); print(k_cv, digits = 3)
  for (l in names(ctrl)) {
    kc <- k_cv[livello == l, k]; kb <- k_bw[livello == l, k_bw]
    cat("\n---", l, "---\n")
    cat("Benchmark:\n");                       print(dcast(sint(l, "benchmark", 0), serie ~ h, value.var = "rmse"))
    cat("PCR / FarmTreat, k della CV =", kc, ":\n"); print(dcast(sint(l, "PCR", kc), serie ~ h, value.var = "rmse"))
    cat("Modello pre di Bai e Wang, k =", kb, ":\n"); print(dcast(sint(l, "PCR", kb), serie ~ h, value.var = "rmse"))
  }
  # Regola proposta (da approvare): divisioni principali se a h = 12, con il k della CV,
  # l'RMSE non peggiora più del 5% rispetto ai gruppi, sia per TOTAL sia per CP111
  cmp <- merge(rmse[metodo == "PCR" & h == 12 & livello == "gruppo"][k_cv[livello == "gruppo"], on = .(livello, k)],
               rmse[metodo == "PCR" & h == 12 & livello == "divisione"][k_cv[livello == "divisione"], on = .(livello, k)],
               by = "serie", suffixes = c("_gruppi", "_divisioni"))
  cmp[, variazione := rmse_divisioni / rmse_gruppi - 1]
  cat("\nRegola (h = 12, k della CV): variazione dell'RMSE passando alle divisioni\n")
  print(cmp[, .(serie, rmse_gruppi = round(rmse_gruppi, 2), rmse_divisioni = round(rmse_divisioni, 2),
                variazione = round(variazione, 3))])
  cat(if (all(cmp$variazione <= soglia_regola))
        "=> Con la regola: DIVISIONI come specificazione principale.\n"
      else "=> Con la regola: GRUPPI come specificazione principale, divisioni come robustezza.\n")
  sink()
  cat("\nFatto. Risultati in", out_dir, "e output/fase1_scelte_trasformazioni/livelli/livelli_scree.png\n")
}

# =====================================================================
# 05_cv_dummy_standardizzazione.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Cross-validation ufficiale (stesso schema di 04_confronto_livelli.R e della
# v2.8: 61 origini, finestra crescente, errore sul log-livello a h = 1, 12, 36)
# usata per due decisioni aperte della Sezione 5.5 del memorandum:
#
#   A. Dummy delle serie croate
#      CP111: gradino dal 2013 + impulso gennaio 2017 (memorandum) contro
#             alternative senza gradino e con tutto il 2017 fuori dalla stima
#             (trasmissione dell'IVA su piu' mesi);
#      TOTAL: due set di medie (memorandum) contro un set, e impulso a
#             maggio 2012 (aumento delle tariffe di elettricita' e gas).
#   B. Standardizzazione dei controlli prima della PCA: si' (memorandum)
#      contro no (solo media 0), per TOTAL e CP111.
#
# Ai controlli: gruppi (k = 3, Bai e Ng) e divisioni (k = 2). Croazia: solo
# pre, tutto ricalcolato a ogni origine. Una dummy croata entra solo se la sua
# data cade nella finestra di stima; nella previsione l'impulso vale 0 e il
# gradino 1. Le medie stagionali croate escludono i mesi con un impulso.
#
# Input:  data/raw/hicp_minr_I25.rds
# Output: output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/cv_*.csv e cv_sintesi.txt
# Prima volta: install.packages(c("data.table", "glmnet"))
# Da eseguire dalla cartella principale del progetto. Tempo: circa 10 minuti.
# =====================================================================
passo_05_cv_dummy_standardizzazione <- function() {
  library(data.table)
  library(glmnet)

  out_dir <- "output/fase1_scelte_trasformazioni/stagionalita_standardizzazione"
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

  ue27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
             "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
  donor <- setdiff(ue27, c("HR", "BG"))
  serie_hr  <- c("TOTAL", "CP111")
  dic04     <- as.Date("2004-12-01")
  fine_pre  <- as.Date("2022-12-01")
  fine_post <- as.Date("2025-12-01")
  k_max  <- 15
  cv_init <- 120
  cv_h   <- 36
  H      <- c(1, 12, 36)
  k_bn   <- c(gruppo = 3, divisione = 2)    # k di Bai e Ng di ciascun livello (v2.10)

  # --- Pannelli (identico a 04_confronto_livelli.R) ----------------------
  h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
  h[, values := as.numeric(values)]
  h[, time := as.Date(paste0(time, "-01"))]
  h <- h[geo %in% c(donor, "HR") & time >= dic04 & time <= fine_post]
  h[, livello := fcase(coicop18 == "TOTAL",            "totale",
                       grepl("^CP[0-9]{2}$", coicop18), "divisione",
                       grepl("^CP[0-9]{3}$", coicop18), "gruppo",
                       default = NA_character_)]
  h <- h[!is.na(livello)]
  h[, id := paste(geo, coicop18, sep = "_")]
  mesi_liv <- seq(dic04, fine_post, by = "month")
  comp <- h[, .(completa = .N == length(mesi_liv) && all(!is.na(values) & values > 0)),
            by = .(id, geo, coicop18, livello)]
  ctrl <- list(
    divisione = comp[completa & geo %in% donor & livello == "divisione", id],
    gruppo    = comp[completa & geo %in% donor & livello == "gruppo",    id])
  id_hr <- paste0("HR_", serie_hr)
  bench_ids <- lapply(setNames(serie_hr, serie_hr), function(s)
    comp[completa & geo %in% donor & coicop18 == s, id])
  tutte <- unique(c(unlist(ctrl), id_hr, unlist(bench_ids)))
  w <- dcast(h[id %in% tutte], time ~ id, value.var = "values")
  setorder(w, time)
  L <- as.matrix(w[, ..tutte])
  infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
  date <- w$time[-1]
  TT   <- nrow(infl)
  T0   <- sum(date <= fine_pre)
  mese <- as.integer(format(date, "%m"))
  anno <- as.integer(format(date, "%Y"))
  stopifnot(TT == 252, T0 == 216, !anyNA(infl))
  cat("Controlli: divisioni =", length(ctrl$divisione), "- gruppi =", length(ctrl$gruppo), "\n")

  destag <- function(X, use) {
    X <- as.matrix(X)
    for (m in 1:12) {
      sel <- mese == m
      mu  <- colMeans(X[use & sel, , drop = FALSE])
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, mu)
    }
    X
  }
  t_of <- function(d) which(date == as.Date(d))

  # --- Specificazioni croate ----------------------------------------------
  # due_set: medie stagionali 2005-12 / 2013-22; gradino: dal 2013; impulsi: date
  mesi17 <- sprintf("2017-%02d-01", 1:12)
  specs <- list(
    TOTAL = list(
      memorandum_due_set      = list(due_set = TRUE,  gradino = FALSE, impulsi = character(0)),
      un_set                  = list(due_set = FALSE, gradino = FALSE, impulsi = character(0)),
      due_set_impulso_mag12   = list(due_set = TRUE,  gradino = FALSE, impulsi = "2012-05-01"),
      due_set_impulso_gen17   = list(due_set = TRUE,  gradino = FALSE, impulsi = "2017-01-01"),
      due_set_solo_forma      = list(due_set = TRUE,  gradino = FALSE, impulsi = character(0),
                                     solo_forma = TRUE)),
    CP111 = list(
      memorandum_gradino_gen17 = list(due_set = FALSE, gradino = TRUE,  impulsi = "2017-01-01"),
      gen17                    = list(due_set = FALSE, gradino = FALSE, impulsi = "2017-01-01"),
      gen_feb_giu17            = list(due_set = FALSE, gradino = FALSE,
                                      impulsi = c("2017-01-01", "2017-02-01", "2017-06-01")),
      tutto_2017               = list(due_set = FALSE, gradino = FALSE, impulsi = mesi17),
      gradino_tutto_2017       = list(due_set = FALSE, gradino = TRUE,  impulsi = mesi17),
      nessuna_dummy            = list(due_set = FALSE, gradino = FALSE, impulsi = character(0))))

  hr_prep <- function(s, sp, o) {
    y   <- infl[, paste0("HR_", s)]
    imp <- sapply(sp$impulsi, t_of)
    imp <- imp[imp <= o]
    est <- seq_len(TT) <= o
    fuori <- seq_len(TT) %in% imp
    out <- y
    regimi <- if (sp$due_set) list(anno < 2013, anno >= 2013) else list(rep(TRUE, TT))
    for (reg in regimi) {
      mu <- sapply(1:12, function(m) mean(y[reg & mese == m & est & !fuori]))
      # solo_forma: il break cambia solo la forma della stagionalita' (medie mensili
      # meno la loro media), non il livello; il livello resta quello di tutto il pre
      if (isTRUE(sp$solo_forma)) mu <- mu - mean(mu) + mean(y[est & !fuori])
      for (m in 1:12) out[reg & mese == m] <- y[reg & mese == m] - mu[m]
    }
    D <- matrix(0, TT, 0)
    if (sp$gradino) D <- cbind(D, gradino = as.numeric(anno >= 2013))
    for (i in imp) D <- cbind(D, as.numeric(seq_len(TT) == i))
    list(y = out, D = D, n_imp = length(imp))
  }

  lasso_bic <- function(Xe, ye, Xf) {
    fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100)
    n   <- length(ye)
    rss <- (1 - fit$dev.ratio) * fit$nulldev
    bic <- n * log(rss / n) + fit$df * log(n)
    bic[fit$df > n / 4] <- Inf
    j <- which.min(bic)
    drop(predict(fit, Xf, s = fit$lambda[j]))
  }

  # --- Cross-validation ----------------------------------------------------
  origini <- cv_init:(T0 - cv_h)
  righe <- list()
  t0 <- Sys.time()
  for (l in names(ctrl)) {
    Xraw <- infl[, ctrl[[l]]]
    for (o in origini) {
      e   <- o + cv_h
      use <- seq_len(TT) <= e
      Xd  <- destag(Xraw, use)[1:e, ]
      for (std in c("standardizzati", "non_standardizzati")) {
        Z  <- scale(Xd, center = TRUE, scale = std == "standardizzati")
        sv <- svd(Z, nu = k_max, nv = k_max)
        for (s in serie_hr) for (nm in names(specs[[s]])) {
          sp <- specs[[s]][[nm]]
          if (std == "non_standardizzati" && !grepl("^memorandum", nm)) next
          pr <- hr_prep(s, sp, o)
          y  <- pr$y[1:e]
          D  <- pr$D[1:e, , drop = FALSE]
          Df <- D
          if (ncol(D) > 0) {
            Df[(o + 1):e, ] <- 0
            if (sp$gradino) Df[(o + 1):e, "gradino"] <- D[(o + 1):e, "gradino"]
          }
          # finestre con mesi del 2017 da prevedere (per CP111)
          m17 <- which(anno == 2017)
          salva <- function(metodo, k, pred) {
            err <- cumsum(y[(o + 1):e] - pred)[H]
            righe[[length(righe) + 1]] <<- data.table(
              livello = l, standardizzazione = std, serie = s, spec = nm, metodo = metodo,
              k = k, origine = o, h = H, errore = err,
              gen17_in_previsione = sapply(H, function(hh) any(m17[1] > o & m17[1] <= o + hh)),
              mesi2017_in_previsione = sapply(H, function(hh) any(m17 > o & m17 <= o + hh)))
          }
          for (k in 1:k_max) {
            Fk <- sv$u[, 1:k, drop = FALSE] * sqrt(e)
            X  <- cbind(1, Fk, D)
            Xf <- cbind(1, Fk, Df)
            b  <- lm.fit(X[1:o, , drop = FALSE], y[1:o])$coefficients
            b[is.na(b)] <- 0
            pred <- drop(Xf[(o + 1):e, , drop = FALSE] %*% b)
            salva("PCR", k, pred)
            if (k == k_bn[[l]]) {
              res <- y[1:o] - drop(X[1:o, , drop = FALSE] %*% b)
              Uid <- Z - sv$u[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], nrow = k) %*%
                         t(sv$v[, 1:k, drop = FALSE])
              salva("FarmTreat", k, pred + lasso_bic(Uid[1:o, ], res, Uid[(o + 1):e, ]))
            }
          }
        }
      }
    }
    cat("CV completata:", l, "-", format(Sys.time() - t0), "\n")
  }
  cv <- rbindlist(righe)
  fwrite(cv, file.path(out_dir, "cv_errori.csv"))

  riassumi <- function(d) d[, .(rmse = sqrt(mean(errore^2)), distorsione = mean(errore),
                                quota_errori_positivi = mean(errore > 0), n_origini = .N),
                            by = .(livello, standardizzazione, serie, spec, metodo, k, h)]
  rmse <- rbind(
    riassumi(cv)[, finestre := "tutte"],
    riassumi(cv[gen17_in_previsione == FALSE])[, finestre := "senza_gen17_in_previsione"],
    riassumi(cv[mesi2017_in_previsione == FALSE])[, finestre := "senza_mesi2017_in_previsione"])
  fwrite(rmse, file.path(out_dir, "cv_rmse.csv"))

  # --- Sintesi ---------------------------------------------------------------
  tab <- function(filtro, titolo) {
    cat("\n", titolo, "\n", sep = "")
    d <- rmse[eval(filtro)]
    d[, cella := sprintf("%.2f (%+.2f)", rmse, distorsione)]
    print(dcast(d, livello + serie + spec + metodo + k ~ paste0("h", h), value.var = "cella"),
          row.names = FALSE)
  }
  sink(file.path(out_dir, "cv_sintesi.txt"), split = TRUE)
  cat("=== CV: RMSE (distorsione media) del log-livello, 61 origini ===\n")
  cat("k = k di Bai e Ng (gruppi 3, divisioni 2). Distorsione > 0: il modello sottostima il livello.\n")
  for (met in c("PCR", "FarmTreat")) for (fin in c("tutte", "senza_gen17_in_previsione",
                                                    "senza_mesi2017_in_previsione")) {
    d <- rmse[standardizzazione == "standardizzati" & finestre == fin & metodo == met &
              k == k_bn[livello]]
    d[, cella := sprintf("%.2f (%+.2f)", rmse, distorsione)]
    cat("\n--- A. Dummy |", met, "| k di Bai e Ng | finestre:", fin, "---\n")
    print(dcast(d, serie + spec ~ livello + paste0("h", h), value.var = "cella"), row.names = FALSE)
  }
  cat("\nNumero di origini per finestre (CP111, h = 12): ",
      paste(rmse[serie == "CP111" & h == 12 & spec == "tutto_2017" & metodo == "PCR" & k == 3 &
                 livello == "gruppo" & standardizzazione == "standardizzati",
                 paste(finestre, n_origini)], collapse = "; "), "\n")

  cat("\n--- B. Standardizzazione: specificazione del memorandum, finestre senza gennaio 2017 per CP111 ---\n")
  B <- rmse[grepl("^memorandum", spec) & metodo == "PCR" &
            ((serie == "CP111" & finestre == "senza_gen17_in_previsione") |
             (serie == "TOTAL" & finestre == "tutte"))]
  cat("\nk di Bai e Ng:\n")
  print(dcast(B[k == k_bn[livello]], livello + serie + h ~ standardizzazione,
              value.var = "rmse"), digits = 3)
  cat("\nk migliore della CV (media TOTAL e CP111 a h = 12) per ciascun caso:\n")
  best <- B[h == 12, .(media = mean(rmse)), by = .(livello, standardizzazione, k)][
    , .SD[which.min(media)], by = .(livello, standardizzazione)]
  print(best, digits = 3)
  print(merge(B, best[, .(livello, standardizzazione, k)], by = c("livello", "standardizzazione", "k"))[
    , .(livello, standardizzazione, k, serie, h, rmse = round(rmse, 3))])
  cat("\nRMSE a h = 12 per k = 1..15 (PCR):\n")
  print(dcast(B[h == 12], livello + serie + k ~ standardizzazione, value.var = "rmse"), digits = 3)
  cat("\nFarmTreat (k di Bai e Ng):\n")
  print(dcast(rmse[grepl("^memorandum", spec) & metodo == "FarmTreat" &
                   ((serie == "CP111" & finestre == "senza_gen17_in_previsione") |
                    (serie == "TOTAL" & finestre == "tutte"))],
              livello + serie + h ~ standardizzazione, value.var = "rmse"), digits = 3)
  sink()
}

# --- Esecuzione dei passi, in ordine --------------------------------------
esegui_passo(passo_04_confronto_livelli)
esegui_passo(passo_05_cv_dummy_standardizzazione)
