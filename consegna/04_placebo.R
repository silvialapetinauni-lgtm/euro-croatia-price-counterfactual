# =========================================================================
# 04_placebo.R
# Fase 4 - Placebo nel tempo e nello spazio
#
# Ogni passo e' una funzione (passo_XX_...) con, sopra, la descrizione di cosa
# fa, dei suoi input e dei suoi output. In fondo al file i passi vengono
# eseguiti in ordine. Da lanciare dalla cartella principale della consegna,
# dopo i file delle fasi precedenti:  Rscript 04_placebo.R
# I percorsi citati nelle descrizioni (R/fase.../NN_nome.R) sono i nomi
# originali dei passi, ora funzioni di questo file.
# =========================================================================

source("00_setup.R")

# =====================================================================
# 21_placebo_tempo.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 4, step 4.1: placebo nel tempo (regola in docs/scelte_cv.md, sezione 9,
# scritta prima di questo script). TOTAL, versione std.
#
#   Data finta gennaio 2017: pre gen 2005 - dic 2016 (144 mesi), post finto
#   gen 2017 - dic 2019 (36 mesi). Nessun dato dopo dicembre 2019. Dati trattati
#   come all'origine di dicembre 2016 della CV (origine 25): Croazia a due blocchi
#   con medie fino a dic 2016 applicate anche al post finto; controlli con 12 medie
#   e standardizzazione su gen 2005 - dic 2019, PCA sugli stessi mesi.
#
#   - FarmTreat (k = 14, gruppi): impatto (t e p con gli errori della CV),
#     cumulato a 12 e 36 mesi e effetto medio con i 109 blocchi di 36 mesi del pre.
#   - Bai e Wang (k = 2, divisioni): impatto (osservato - controfattuale pre,
#     come in 14_bai_wang.R) ed effetto medio con IC HAC.
#   - Benchmark OLS: impatto, dalla CV (le sue previsioni all'origine 25 sono gia'
#     questo placebo).
#   - Bai e Ng: rho2 = 0,683 < 0,71 all'origine 25 -> solo descrittivo, dalla CV.
#   Errori della CV a h = 1 senza l'origine di dicembre 2016 (n = 60).
#
# Le funzioni non si riscrivono: farmtreat() da 18_farmtreat.R; pca_bw(),
# bai_wang() e le funzioni HAC da 14_bai_wang.R (si valutano solo le loro
# definizioni, senza eseguire gli script).
#
# Controlli (se uno fallisce lo script si ferma):
#   A. le 36 previsioni di FarmTreat e di Bai e Wang (controfattuale pre)
#      coincidono con quelle della CV all'origine di dicembre 2016;
#   B. la Croazia "vera" del post finto coincide con il "vero" della CV;
#   C. nessun dato dopo dicembre 2019 entra nelle stime (matrici tagliate);
#   D. 109 blocchi, 60 errori della CV per metodo, rho2 letto dalla diagnostica.
#
# Input:  data/processed/controlli_{gruppi,divisioni}/*_inflazione_grezza.rds
#         data/processed/croazia/hr_inflazione_grezza.rds
#         output/fase2_cv/{previsioni_cv.rds, errori_cv.csv, diagnostica_bai_ng.csv}
#         output/fase3_stime/{farmtreat_sintesi,bai_wang_sintesi,tre_numeri_sintesi}.csv (stime vere, per il confronto)
# Output: output/fase4_robustezza/placebo_tempo_sintesi.csv
#         output/fase4_robustezza/placebo_tempo_mensile.csv
#         output/fase4_robustezza/figure/placebo_tempo.png
#         output/fase4_robustezza/controlli_21_placebo_tempo.txt
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================
passo_21_placebo_tempo <- function() {
  library(data.table)
  library(glmnet)

  out_dir <- file.path(path_output, "fase4_robustezza")
  dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)
  leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

  # --- Funzioni degli script 14 e 18 (solo le definizioni) ---------------------------
  definizioni <- function(passo, nomi) {
    env <- new.env()
    for (x in corpo_passo("03_stime.R", passo)) {
      if (is.call(x) && identical(x[[1]], as.name("<-")) && is.name(x[[2]]) &&
          as.character(x[[2]]) %in% nomi) eval(x, envir = env)
    }
    stopifnot(all(nomi %in% ls(env)))
    env
  }
  f14 <- definizioni("passo_14_bai_wang",
                     c("z95", "lag_nw", "hac_vcov", "lrv_nw", "pca_bw", "ols", "regime",
                       "controfattuale", "var_fattori", "bai_wang"))
  f18 <- definizioni("passo_18_farmtreat", c("farmtreat", "blocchi", "q"))
  T1 <- 36L
  assign("T1", T1, envir = f18)                       # blocchi() usa T1, come nello script 18
  k_ft <- 14L
  k_bw <- k_bai_wang

  # --- Dati, tagliati a dicembre 2019 ---------------------------------------------------------
  gr_g <- leggi("controlli_gruppi", "controlli_gruppi_inflazione_grezza.rds")
  gr_d <- leggi("controlli_divisioni", "controlli_divisioni_inflazione_grezza.rds")
  hr_g <- leggi("croazia", "hr_inflazione_grezza.rds")
  date <- as.Date(gr_g$time)
  stopifnot(identical(as.Date(gr_d$time), date), identical(as.Date(hr_g$time), date))

  o <- which(date == as.Date("2016-12-01"))           # ultimo mese del pre finto
  e <- o + T1                                         # dicembre 2019
  pre  <- 1:o
  post <- (o + 1):e
  stopifnot(o == 144, date[e] == as.Date("2019-12-01"), date[post[1]] == as.Date("2017-01-01"))
  mese  <- as.integer(format(date[1:e], "%m"))
  anno  <- as.integer(format(date[1:e], "%Y"))

  # Controlli: 12 medie sui mesi 1..e, poi standardizzazione sugli stessi mesi
  destag_ctrl <- function(X) {
    X <- X[1:e, , drop = FALSE]
    for (mm in 1:12) {
      sel <- mese == mm
      X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, colMeans(X[sel, , drop = FALSE]))
    }
    scale(X)
  }
  Z_g <- destag_ctrl(as.matrix(gr_g[, -1]))
  Z_d <- destag_ctrl(as.matrix(gr_d[, -1]))
  # Croazia: due blocchi (fino al 2012, dal 2013), medie sui mesi del pre finto
  y_gr <- hr_g$HR_TOTAL[1:e]
  blocco <- ifelse(anno <= 2012, 1L, 2L)
  y <- y_gr
  for (b in 1:2) for (m in 1:12) {
    sel <- blocco == b & mese == m
    y[sel] <- y_gr[sel] - mean(y_gr[sel & seq_len(e) <= o])
  }

  prev_cv <- as.data.table(readRDS(file.path(path_output, "fase2_cv", "previsioni_cv.rds")))[
    serie == "TOTAL" & versione == "std" & data_origine == as.Date("2016-12-01")]
  errori <- fread(file.path(path_output, "fase2_cv", "errori_cv.csv"))[
    serie == "TOTAL" & versione == "std" & h == 1 & usata == TRUE]
  diag_bn <- fread(file.path(path_output, "fase2_cv", "diagnostica_bai_ng.csv"))[
    serie == "TOTAL" & versione == "std" & as.Date(data_origine) == as.Date("2016-12-01")]
  prev_di <- function(m, kk = NULL) {
    d <- prev_cv[metodo == m]
    if (!is.null(kk)) d <- d[k == kk]
    d[order(h)]
  }

  sink(file.path(out_dir, "controlli_21_placebo_tempo.txt"), split = TRUE)
  ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }
  cat("=== Controlli di 21_placebo_tempo.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

  # --- Stime ------------------------------------------------------------------------------------
  ft <- f18$farmtreat(Z_g, y, pre, k_ft, TRUE)
  bw <- f14$bai_wang(f14$pca_bw(Z_d, k_bw), y, pre, post)

  # A-C. Controlli contro la CV
  cv_ft <- prev_di("FarmTreat", k_ft); cv_bw <- prev_di("BaiWang_pre"); cv_ols <- prev_di("OLS_benchmark")
  cv_bn <- prev_di("BaiNg_ristima")
  stopifnot(nrow(cv_ft) == T1, nrow(cv_bw) == T1, nrow(cv_ols) == T1, nrow(cv_bn) == T1,
            identical(as.Date(cv_ft$mese), date[post]))
  cA <- data.table(controllo = c("A. FarmTreat = CV", "A. Bai e Wang (controfattuale pre) = CV",
                                 "B. Croazia vera = vero della CV", "C. righe usate (fino a dic 2019)"),
                   valore = c(max(abs(ft$cf[post] - cv_ft$previsto)),
                              max(abs(bw$mensile$controfattuale_pre - cv_bw$previsto)),
                              max(abs(y[post] - cv_ft$vero)), nrow(Z_g)))
  print(cA, row.names = FALSE, digits = 3)
  okA <- cA$valore[1] < 1e-8 && cA$valore[2] < 1e-8
  okB <- cA$valore[3] < 1e-6
  okC <- nrow(Z_g) == e && nrow(Z_d) == e && length(y) == e
  cat("   A:", okA, "| B:", okB, "| C:", okC, "\n\n")
  if (!(okA && okB && okC)) ferma("Il placebo non coincide con la CV all'origine di dicembre 2016: nessuna stima.")

  # --- FarmTreat: percorso, cumulato e blocchi ----------------------------------------------------
  eff <- y[post] - ft$cf[post]
  cum <- cumsum(eff)
  B   <- f18$blocchi(y[pre] - ft$cf[pre])
  Bc  <- t(apply(B, 1, cumsum))
  okD1 <- all(dim(B) == c(109, 36))
  p_bl <- (1 + colSums(abs(Bc) >= rep(abs(cum), each = nrow(Bc)))) / (nrow(Bc) + 1)
  mensile <- data.table(serie = "TOTAL", versione = "std", metodo = "FarmTreat", mese = date[post], h = seq_len(T1),
                        osservato = y[post], controfattuale = ft$cf[post], effetto = eff,
                        banda_inf = eff - f18$q(B, 0.975), banda_sup = eff - f18$q(B, 0.025),
                        cumulato = cum, cum_banda_inf = cum - f18$q(Bc, 0.975),
                        cum_banda_sup = cum - f18$q(Bc, 0.025), cum_p_blocchi = p_bl)

  # --- Impatto: errori della CV a h = 1 senza l'origine di dicembre 2016 --------------------------
  err_senza <- function(m, kk = NULL) {
    d <- errori[metodo == m & as.Date(data_origine) != as.Date("2016-12-01")]
    if (!is.null(kk)) d <- d[k == kk]
    d$err_liv
  }
  test_impatto <- function(metodo, effetto, err) {
    rmse <- sqrt(mean(err^2))
    data.table(metodo = metodo, quantita = "impatto_gen2017", stima = effetto, rmse_cv_h1 = rmse,
               soglia = f14$z95 * rmse, t = effetto / rmse, n_errori_cv = length(err),
               p_value = (1 + sum(abs(err) >= abs(effetto))) / (length(err) + 1), metodo_p = "empirico sulla CV")
  }
  e_ft <- err_senza("FarmTreat", k_ft); e_bw <- err_senza("BaiWang_pre"); e_ols <- err_senza("OLS_benchmark")
  okD2 <- length(e_ft) == 60 && length(e_bw) == 60 && length(e_ols) == 60
  imp <- rbind(test_impatto("FarmTreat", eff[1], e_ft),
               test_impatto("BaiWang_pre", y[post[1]] - bw$mensile$controfattuale_pre[1], e_bw),
               test_impatto("OLS_benchmark", cv_ols$vero[1] - cv_ols$previsto[1], e_ols))

  # --- Sintesi -------------------------------------------------------------------------------------
  se_bw <- sqrt(bw$medio$v_reg + bw$medio$v_f)
  rho2 <- diag_bn$cc2
  okD3 <- length(rho2) == 1 && abs(rho2 - 0.683) < 0.001
  bn_medio <- mean(cv_bn$vero - cv_bn$previsto)
  sintesi <- rbind(
    imp,
    data.table(metodo = "FarmTreat", quantita = c("cumulato_dic2017", "cumulato_dic2019"),
               stima = cum[c(12, 36)], banda_inf = mensile$cum_banda_inf[c(12, 36)],
               banda_sup = mensile$cum_banda_sup[c(12, 36)], p_value = p_bl[c(12, 36)],
               n_errori_cv = NA_integer_, metodo_p = "109 blocchi del pre finto"),
    data.table(metodo = "FarmTreat", quantita = "effetto_medio_36_mesi", stima = cum[36] / T1,
               banda_inf = mensile$cum_banda_inf[36] / T1, banda_sup = mensile$cum_banda_sup[36] / T1,
               p_value = p_bl[36], metodo_p = "109 blocchi del pre finto (cumulato / 36)"),
    data.table(metodo = "BaiWang_pre", quantita = "effetto_medio_36_mesi", stima = bw$medio$stima,
               banda_inf = bw$medio$stima - f14$z95 * se_bw, banda_sup = bw$medio$stima + f14$z95 * se_bw,
               p_value = 2 * pnorm(-abs(bw$medio$stima / se_bw)), metodo_p = "HAC (come 14_bai_wang.R)"),
    data.table(metodo = "BaiNg_ristima", quantita = c("impatto_gen2017", "effetto_medio_36_mesi"),
               stima = c(cv_bn$vero[1] - cv_bn$previsto[1], bn_medio),
               metodo_p = paste0("descrittivo: rho2 = ", round(rho2, 3), " < 0,71 (dalla CV)")),
    fill = TRUE)

  # Lettura della sezione 9: "nessun effetto trovato", quantita' per quantita'
  sintesi[, nessun_effetto := NA_character_]
  sintesi[quantita == "impatto_gen2017" & !grepl("descrittivo", metodo_p),
          nessun_effetto := fifelse(abs(t) < f14$z95 & p_value >= 0.05, "si", "no")]
  sintesi[grepl("cumulato", quantita) | (quantita == "effetto_medio_36_mesi" & !grepl("descrittivo", metodo_p)),
          nessun_effetto := fifelse(grepl("blocchi", metodo_p),
                                    fifelse(p_value >= 0.05, "si", "no"),
                                    fifelse(banda_inf <= 0 & banda_sup >= 0, "si", "no"))]

  # Stime vere della Fase 3 accanto (stessa quantita', post gen 2023 - dic 2025)
  vere <- fread(file.path(path_output, "fase3_stime", "tre_numeri_sintesi.csv"))[serie == "TOTAL"]
  ft_s <- fread(file.path(path_output, "fase3_stime", "farmtreat_sintesi.csv"))[serie == "TOTAL" & versione == "std"]
  vera <- function(m, q) {
    q3 <- c(impatto_gen2017 = "impatto_gen2023", cumulato_dic2017 = "cumulato_dic2023",
            cumulato_dic2019 = "cumulato_dic2025", effetto_medio_36_mesi = "effetto_medio_36_mesi")[[q]]
    v <- vere[metodo == m & esito == q3, effetto]
    if (!length(v) && m == "FarmTreat") v <- ft_s[quantita == q3, stima]
    if (length(v)) v[1] else NA_real_
  }
  sintesi[, stima_vera_fase3 := mapply(vera, metodo, quantita)]
  setcolorder(sintesi, c("metodo", "quantita", "stima", "stima_vera_fase3", "rmse_cv_h1", "soglia", "t",
                         "n_errori_cv", "p_value", "banda_inf", "banda_sup", "metodo_p", "nessun_effetto"))

  cat("D. Blocchi 109 x 36:", okD1, "| 60 errori della CV per metodo:", okD2,
      "| rho2 di Bai e Ng all'origine 25 =", round(rho2, 3), "(", okD3, ")\n\n")
  if (!(okD1 && okD2 && okD3)) ferma("Controllo D non superato.")
  cat("Lasso di FarmTreat sul pre finto:", length(ft$theta), "serie selezionate",
      if (length(ft$theta)) paste0("(", paste(names(ft$theta), collapse = ", "), ")") else "", "\n\n")
  cat("Placebo, gennaio 2017 (36 mesi), TOTAL std\n")
  print(sintesi[, .(metodo, quantita, stima, stima_vera_fase3, t, p_value, banda_inf, banda_sup, nessun_effetto)],
        row.names = FALSE, digits = 3)
  sink()

  # --- Salvataggio --------------------------------------------------------------------------------------
  arrotonda <- function(d) {
    num <- names(d)[sapply(d, is.double)]
    d[, (num) := lapply(.SD, round, 6), .SDcols = num]
  }
  fwrite(arrotonda(copy(sintesi)), file.path(out_dir, "placebo_tempo_sintesi.csv"))
  fwrite(arrotonda(copy(mensile)), file.path(out_dir, "placebo_tempo_mensile.csv"))

  # --- Figura: cumulato di FarmTreat, placebo (2017-2019) e stima vera (2023-2025) -----------------------
  dir.create(file.path(out_dir, "figure"), showWarnings = FALSE)
  vero <- fread(file.path(path_output, "fase3_stime", "farmtreat_mensile.csv"))[serie == "TOTAL" & versione == "std"][order(h)]
  blu <- "#2a78d6"; aran <- "#eb6834"; ink2 <- "#52514e"
  png(file.path(out_dir, "figure", "placebo_tempo.png"), width = 1500, height = 820, res = 160)
  par(mar = c(4.2, 4.5, 3, 1), col.axis = ink2, fg = ink2)
  yl <- range(mensile$cum_banda_inf, mensile$cum_banda_sup, vero$cum_banda_inf, vero$cum_banda_sup)
  plot(1:36, vero$cumulato, type = "n", ylim = yl, xlab = "months after (placebo) adoption",
       ylab = "percentage points", main = "FarmTreat, TOTAL: cumulated effect, true and placebo",
       adj = 0, font.main = 1, col.main = "#0b0b0b")
  polygon(c(1:36, 36:1), c(vero$cum_banda_inf, rev(vero$cum_banda_sup)), col = "#2a78d633", border = NA)
  polygon(c(1:36, 36:1), c(mensile$cum_banda_inf, rev(mensile$cum_banda_sup)), col = "#eb683433", border = NA)
  abline(h = 0, col = ink2)
  lines(1:36, vero$cumulato, col = blu, lwd = 2.4)
  lines(1:36, mensile$cumulato, col = aran, lwd = 2.4, lty = 2)
  legend("topleft", bty = "n", cex = 0.85, lwd = 2.4, lty = c(1, 2), col = c(blu, aran),
         legend = c("true: euro in January 2023 (95% band)", "placebo: January 2017 (95% band)"))
  invisible(dev.off())
  cat("\nScritti placebo_tempo_sintesi.csv, placebo_tempo_mensile.csv, controlli_21_placebo_tempo.txt, figure/placebo_tempo.png in", out_dir, "\n")
}

# =====================================================================
# 22_placebo_spazio.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 4, step 4.2: placebo nello spazio (regola in docs/scelte_cv.md,
# sezione 10, scritta prima di questo script). TOTAL, versione std, FarmTreat.
#
#   Ognuno dei 14 paesi del pool nell'UE da prima del 2004 fa, a turno, il
#   finto trattato a gennaio 2023:
#   - y = TOTAL del paese (benchmark_TOTAL_inflazione_grezza), destagionalizzata
#     con un solo set di 12 medie sui mesi del pre (gen 2005 - dic 2022);
#   - controlli = pannello dei gruppi della stima vera (destag_std), senza le
#     serie del paese; la Croazia non e' mai tra i controlli (opzione A);
#   - FarmTreat k = 14, std, stima fino a dic 2022 (funzione di 18_farmtreat.R).
#   Statistica: RMSE post / RMSE pre. Croazia: la stima della Fase 3, rifatta
#   con la stessa funzione e controllata su farmtreat_mensile.csv.
#   Lettura: posizione della Croazia tra 15; p = (1 + #placebo >= Croazia) / 15.
#   Impatto e cumulato a dic 2025 solo descrittivi.
#
# Controlli (se uno fallisce lo script si ferma):
#   A. Croazia rifatta = farmtreat_mensile.csv (effetti del post);
#   B. per ogni paese: tolte tutte e sole le sue serie, nessuna serie croata nei
#      controlli, 14 paesi;
#   C. y del paese: medie del pre per mese uguali a zero dopo la destagionalizzazione.
#
# Input:  data/processed/controlli_gruppi/controlli_gruppi_destag_std.rds
#         data/processed/benchmark/benchmark_TOTAL_inflazione_grezza.rds
#         data/processed/croazia/hr_destag_2blocchi.rds
#         output/fase3_stime/farmtreat_mensile.csv (controllo A)
#         R/fase3_stime/18_farmtreat.R (solo la funzione farmtreat)
# Output: output/fase4_robustezza/placebo_spazio_sintesi.csv
#         output/fase4_robustezza/placebo_spazio_mensile.csv
#         output/fase4_robustezza/figure/placebo_spazio.png
#         output/fase4_robustezza/controlli_22_placebo_spazio.txt
# Da eseguire dalla cartella principale del progetto. Tempo: meno di un minuto.
# =====================================================================
passo_22_placebo_spazio <- function() {
  library(data.table)
  library(glmnet)

  out_dir <- file.path(path_output, "fase4_robustezza")
  dir.create(file.path(out_dir, "figure"), recursive = TRUE, showWarnings = FALSE)
  leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

  # --- farmtreat() da 18_farmtreat.R (solo la definizione) -------------------------------
  f18 <- new.env()
  for (x in corpo_passo("03_stime.R", "passo_18_farmtreat")) {
    if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("farmtreat")))
      eval(x, envir = f18)
  }
  stopifnot(exists("farmtreat", envir = f18, inherits = FALSE))
  k_ft <- 14L
  paesi <- c("AT", "BE", "DE", "DK", "EL", "ES", "FI", "FR", "IE", "IT", "LU", "NL", "PT", "SE")

  # --- Dati ------------------------------------------------------------------------------------
  ctrl <- leggi("controlli_gruppi", "controlli_gruppi_destag_std.rds")
  bench <- leggi("benchmark", "benchmark_TOTAL_inflazione_grezza.rds")
  hr <- leggi("croazia", "hr_destag_2blocchi.rds")
  date <- as.Date(ctrl$time)
  stopifnot(identical(as.Date(bench$time), date), identical(as.Date(hr$time), date))
  Z_all <- as.matrix(ctrl[, -1])
  paese_col <- substr(colnames(Z_all), 1, 2)
  pre  <- which(date <= last_pre)
  post <- which(date >= treatment_date & date <= sample_end)
  stopifnot(length(pre) == 216, length(post) == 36, all(paesi %in% paese_col), !any(paese_col == "HR"))
  mese <- as.integer(format(date, "%m"))

  sink(file.path(out_dir, "controlli_22_placebo_spazio.txt"), split = TRUE)
  ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }
  cat("=== Controlli di 22_placebo_spazio.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

  # Una unita' trattata: effetti del post e rapporto RMSE post / RMSE pre
  stima_unita <- function(y, Z) {
    ft  <- f18$farmtreat(Z, y, pre, k_ft, TRUE)
    res <- y[pre] - ft$cf[pre]
    eff <- y[post] - ft$cf[post]
    list(eff = eff, rmse_pre = sqrt(mean(res^2)), rmse_post = sqrt(mean(eff^2)), n_lasso = length(ft$theta))
  }

  # --- A. Croazia: stima della Fase 3 ----------------------------------------------------------------
  hr_st <- stima_unita(hr$HR_TOTAL, Z_all)
  ft_m <- fread(file.path(path_output, "fase3_stime", "farmtreat_mensile.csv"))[serie == "TOTAL" & versione == "std"][order(h)]
  cA <- max(abs(hr_st$eff - ft_m$effetto))
  cat("A. Croazia rifatta contro farmtreat_mensile.csv: max differenza", format(cA, digits = 2), "\n")
  okA <- cA < 1e-5
  if (!okA) ferma("La stima croata non coincide con la Fase 3.")

  # --- Placebo: 14 paesi --------------------------------------------------------------------------------
  cB <- list(); cC <- numeric(0)
  placebo <- lapply(paesi, function(p) {
    yg <- bench[[paste0(p, "_TOTAL")]]
    y  <- yg
    for (m in 1:12) {                                  # un solo set di medie, sui mesi del pre
      sel <- mese == m
      y[sel] <- yg[sel] - mean(yg[sel & seq_along(yg) %in% pre])
    }
    cC[p] <<- max(abs(tapply(y[pre], mese[pre], mean)))
    tieni <- paese_col != p
    cB[[p]] <<- data.table(paese = p, tolte = sum(!tieni), restano = sum(tieni),
                           paese_ancora = any(paese_col[tieni] == p), croazia = any(paese_col[tieni] == "HR"))
    c(list(paese = p), stima_unita(y, Z_all[, tieni, drop = FALSE]))
  })
  cB <- rbindlist(cB)
  cat("\nB. Serie tolte dai controlli per ogni paese\n")
  print(cB, row.names = FALSE)
  okB <- length(placebo) == 14 && all(cB$tolte > 0) && !any(cB$paese_ancora) && !any(cB$croazia) &&
    all(cB$tolte + cB$restano == ncol(Z_all))
  cat("   esito:", okB, "\n")
  cat("C. Medie del pre per mese dopo la destagionalizzazione (max |media|):", format(max(cC), digits = 2), "\n")
  okC <- max(cC) < 1e-10
  cat("   esito:", okC, "\n\n")
  if (!(okB && okC)) ferma("Controlli B o C non superati.")

  # --- Sintesi ----------------------------------------------------------------------------------------
  riga <- function(nome, s) data.table(unita = nome, rmse_pre = s$rmse_pre, rmse_post = s$rmse_post,
                                       rapporto = s$rmse_post / s$rmse_pre, impatto_gen2023 = s$eff[1],
                                       cumulato_dic2025 = sum(s$eff), n_lasso = s$n_lasso)
  sintesi <- rbind(riga("HR", hr_st), rbindlist(lapply(placebo, function(s) riga(s$paese, s))))
  sintesi[, posizione := frank(-rapporto, ties.method = "min")]
  setorder(sintesi, posizione)
  r_hr <- sintesi[unita == "HR", rapporto]
  p_hr <- (1 + sum(sintesi[unita != "HR", rapporto] >= r_hr)) / 15
  pos_hr <- sintesi[unita == "HR", posizione]
  cat("Placebo nello spazio, FarmTreat, TOTAL std (ordine decrescente del rapporto RMSE post / RMSE pre)\n")
  print(sintesi, row.names = FALSE, digits = 3)
  cat("\nCroazia: posizione", pos_hr, "su 15; p =", round(p_hr, 3), "(minimo 1/15 = 0,067)\n")
  cat("\nSintesi dei controlli: A =", okA, "| B =", okB, "| C =", okC, "\n")
  sink()

  mensile <- rbind(data.table(unita = "HR", mese = date[post], h = seq_along(post), effetto = hr_st$eff),
                   rbindlist(lapply(placebo, function(s) data.table(unita = s$paese, mese = date[post],
                                                                   h = seq_along(post), effetto = s$eff))))
  mensile[, cumulato := cumsum(effetto), by = unita]
  sintesi[, `:=`(p_croazia = fifelse(unita == "HR", p_hr, NA_real_))]

  arrotonda <- function(d) {
    num <- names(d)[sapply(d, is.double)]
    d[, (num) := lapply(.SD, round, 6), .SDcols = num]
  }
  fwrite(arrotonda(copy(sintesi)), file.path(out_dir, "placebo_spazio_sintesi.csv"))
  fwrite(arrotonda(copy(mensile)), file.path(out_dir, "placebo_spazio_mensile.csv"))

  # --- Figura: percorsi cumulati (A) e rapporto RMSE (B) --------------------------------------------------
  blu <- "#2a78d6"; grigio <- "#9a9993"; ink2 <- "#52514e"
  png(file.path(out_dir, "figure", "placebo_spazio.png"), width = 2000, height = 760, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4.5, 3, 1), col.axis = ink2, fg = ink2)
  yl <- range(mensile$cumulato)
  plot(date[post], mensile[unita == "HR", cumulato], type = "n", ylim = yl, xlab = "",
       ylab = "percentage points", main = "A. Cumulated effect: Croatia and 14 placebos", adj = 0,
       font.main = 1, col.main = "#0b0b0b")
  abline(h = 0, col = ink2)
  for (p in paesi) lines(date[post], mensile[unita == p, cumulato], col = grigio, lwd = 1)
  lines(date[post], mensile[unita == "HR", cumulato], col = blu, lwd = 2.6)
  legend("topleft", legend = c("Croatia", "placebo countries (EU before 2004)"), col = c(blu, grigio),
         lwd = c(2.6, 1), bty = "n", cex = 0.85)
  ord <- sintesi[order(rapporto)]
  bp <- barplot(ord$rapporto, horiz = TRUE, names.arg = ord$unita, las = 1, border = NA,
                col = ifelse(ord$unita == "HR", blu, grigio), xlab = "RMSE post / RMSE pre",
                main = paste0("B. Post/pre RMSE ratio: Croatia ", pos_hr, " of 15"), adj = 0, font.main = 1,
                col.main = "#0b0b0b", cex.names = 0.8)
  invisible(dev.off())

  cat("\nScritti placebo_spazio_sintesi.csv, placebo_spazio_mensile.csv, figure/placebo_spazio.png in", out_dir, "\n")
}

# =====================================================================
# 23_placebo_spazio_cp111.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 4, facoltativo: placebo nello spazio sull'impatto di CP111 (regola in
# docs/scelte_cv.md, sezione 11, scritta prima di questo script).
# PREPARATO, NON USATO: la decisione di farlo e' arrivata dopo aver visto i
# risultati di TOTAL; se entra nel paper va dichiarato.
#
#   Ognuno dei 14 paesi del pool nell'UE da prima del 2004 fa, a turno, il
#   finto trattato a gennaio 2023, come in 22_placebo_spazio.R ma con CP111:
#   - y = CP111 del paese (controlli_gruppi_inflazione_grezza), un set di 12
#     medie sui mesi del pre; nessun impulso;
#   - controlli = pannello dei gruppi della stima vera (destag_std) senza le
#     serie del paese; la Croazia non e' mai tra i controlli;
#   - FarmTreat k = 14, std, stima fino a dic 2022 (funzione di 18_farmtreat.R).
#   Croazia: stima della Fase 3 (hr_destag_2blocchi, impulso di gennaio 2017),
#   controllata sull'impatto di farmtreat_sintesi.csv.
#   Statistica: |impatto gen 2023| / RMSE pre (Croazia: pre senza gen 2017).
#   Lettura: posizione della Croazia tra 15; p = (1 + #placebo >= Croazia) / 15.
#
# Input:  data/processed/controlli_gruppi/controlli_gruppi_{destag_std,inflazione_grezza}.rds
#         data/processed/croazia/hr_destag_2blocchi.rds, data/processed/supporto/calendario.rds
#         output/fase3_stime/farmtreat_sintesi.csv (controllo A)
# Output: output/fase4_robustezza/placebo_spazio_cp111_sintesi.csv
#         output/fase4_robustezza/figure/placebo_spazio_cp111.png
#         output/fase4_robustezza/controlli_23_placebo_spazio_cp111.txt
# Da eseguire dalla cartella principale del progetto. Tempo: meno di un minuto.
# =====================================================================
passo_23_placebo_spazio_cp111 <- function() {
  library(data.table)
  library(glmnet)

  out_dir <- file.path(path_output, "fase4_robustezza")
  dir.create(file.path(out_dir, "figure"), recursive = TRUE, showWarnings = FALSE)
  leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

  f18 <- new.env()
  for (x in corpo_passo("03_stime.R", "passo_18_farmtreat")) {
    if (is.call(x) && identical(x[[1]], as.name("<-")) && identical(x[[2]], as.name("farmtreat")))
      eval(x, envir = f18)
  }
  stopifnot(exists("farmtreat", envir = f18, inherits = FALSE))
  k_ft <- 14L
  paesi <- c("AT", "BE", "DE", "DK", "EL", "ES", "FI", "FR", "IE", "IT", "LU", "NL", "PT", "SE")

  # --- Dati -------------------------------------------------------------------------------------
  ctrl  <- leggi("controlli_gruppi", "controlli_gruppi_destag_std.rds")
  grez  <- leggi("controlli_gruppi", "controlli_gruppi_inflazione_grezza.rds")
  hr    <- leggi("croazia", "hr_destag_2blocchi.rds")
  cal   <- leggi("supporto", "calendario.rds")
  date  <- as.Date(ctrl$time)
  stopifnot(identical(as.Date(grez$time), date), identical(as.Date(hr$time), date),
            identical(as.Date(cal$time), date))
  Z_all <- as.matrix(ctrl[, -1])
  paese_col <- substr(colnames(Z_all), 1, 2)
  pre  <- which(date <= last_pre)
  post <- which(date >= treatment_date & date <= sample_end)
  stopifnot(length(pre) == 216, length(post) == 36, !any(paese_col == "HR"),
            all(paste0(paesi, "_CP111") %in% names(grez)))
  mese  <- as.integer(format(date, "%m"))
  imp17 <- cbind(imp17 = as.numeric(cal$impulso_CP111_2017 == 1))
  stopifnot(sum(imp17) == 1, date[imp17[, 1] == 1] == as.Date("2017-01-01"))

  sink(file.path(out_dir, "controlli_23_placebo_spazio_cp111.txt"), split = TRUE)
  ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }
  cat("=== Controlli di 23_placebo_spazio_cp111.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n",
      "PREPARATO, NON USATO (scelte_cv.md, sezione 11)\n\n", sep = "")

  # Impatto e RMSE pre di un'unita' trattata (mesi_pre: mesi su cui si calcola l'RMSE pre)
  stima_unita <- function(y, Z, D = NULL, mesi_pre = pre) {
    ft <- f18$farmtreat(Z, y, pre, k_ft, TRUE, D)
    list(impatto = y[post[1]] - ft$cf[post[1]],
         rmse_pre = sqrt(mean((y[mesi_pre] - ft$cf[mesi_pre])^2)), n_lasso = length(ft$theta))
  }

  # --- A. Croazia --------------------------------------------------------------------------------
  hr_st <- stima_unita(hr$HR_CP111, Z_all, imp17, mesi_pre = setdiff(pre, which(imp17[, 1] == 1)))
  imp_fase3 <- fread(file.path(path_output, "fase3_stime", "farmtreat_sintesi.csv"))[
    serie == "CP111" & versione == "std" & quantita == "impatto_gen2023", stima]
  cA <- abs(hr_st$impatto - imp_fase3)
  cat("A. Impatto croato rifatto contro farmtreat_sintesi.csv: differenza", format(cA, digits = 2), "\n")
  okA <- cA < 1e-5
  if (!okA) ferma("L'impatto croato non coincide con la Fase 3.")

  # --- Placebo -----------------------------------------------------------------------------------------
  cC <- numeric(0); cB <- list()
  placebo <- lapply(paesi, function(p) {
    yg <- grez[[paste0(p, "_CP111")]]
    y  <- yg
    for (m in 1:12) {
      sel <- mese == m
      y[sel] <- yg[sel] - mean(yg[sel & seq_along(yg) %in% pre])
    }
    cC[p] <<- max(abs(tapply(y[pre], mese[pre], mean)))
    tieni <- paese_col != p
    cB[[p]] <<- data.table(paese = p, tolte = sum(!tieni), paese_ancora = any(paese_col[tieni] == p))
    c(list(paese = p), stima_unita(y, Z_all[, tieni, drop = FALSE]))
  })
  cB <- rbindlist(cB)
  okB <- length(placebo) == 14 && all(cB$tolte > 0) && !any(cB$paese_ancora)
  okC <- max(cC) < 1e-10
  cat("B. Serie del paese tolte dai controlli (14 paesi):", okB, "\n")
  cat("C. Medie del pre per mese nulle dopo la destagionalizzazione:", okC, "\n\n")
  if (!(okB && okC)) ferma("Controlli B o C non superati.")

  # --- Sintesi ------------------------------------------------------------------------------------------
  riga <- function(nome, s) data.table(unita = nome, impatto_gen2023 = s$impatto, rmse_pre = s$rmse_pre,
                                       impatto_normalizzato = abs(s$impatto) / s$rmse_pre, n_lasso = s$n_lasso)
  sintesi <- rbind(riga("HR", hr_st), rbindlist(lapply(placebo, function(s) riga(s$paese, s))))
  sintesi[, posizione := frank(-impatto_normalizzato, ties.method = "min")]
  setorder(sintesi, posizione)
  s_hr <- sintesi[unita == "HR", impatto_normalizzato]
  p_hr <- (1 + sum(sintesi[unita != "HR", impatto_normalizzato] >= s_hr)) / 15
  pos_hr <- sintesi[unita == "HR", posizione]
  sintesi[, p_croazia := fifelse(unita == "HR", p_hr, NA_real_)]
  cat("Placebo nello spazio, impatto di CP111 (ordine decrescente di |impatto| / RMSE pre)\n")
  print(sintesi, row.names = FALSE, digits = 3)
  cat("\nCroazia: posizione", pos_hr, "su 15; p =", round(p_hr, 3), "(minimo 1/15 = 0,067)\n")
  cat("\nSintesi dei controlli: A =", okA, "| B =", okB, "| C =", okC, "\n")
  sink()

  num <- names(sintesi)[sapply(sintesi, is.double)]
  fwrite(copy(sintesi)[, (num) := lapply(.SD, round, 6), .SDcols = num],
         file.path(out_dir, "placebo_spazio_cp111_sintesi.csv"))

  # --- Figura -------------------------------------------------------------------------------------------
  blu <- "#2a78d6"; grigio <- "#9a9993"; ink2 <- "#52514e"
  png(file.path(out_dir, "figure", "placebo_spazio_cp111.png"), width = 2000, height = 760, res = 160)
  par(mfrow = c(1, 2), mar = c(4, 4, 3, 1), col.axis = ink2, fg = ink2)
  o1 <- sintesi[order(impatto_gen2023)]
  barplot(o1$impatto_gen2023, horiz = TRUE, names.arg = o1$unita, las = 1, border = NA, cex.names = 0.8,
          col = ifelse(o1$unita == "HR", blu, grigio), xlab = "percentage points",
          main = "A. Restaurants and cafes: impact in January 2023", adj = 0, font.main = 1, col.main = "#0b0b0b")
  abline(v = 0, col = ink2)
  o2 <- sintesi[order(impatto_normalizzato)]
  barplot(o2$impatto_normalizzato, horiz = TRUE, names.arg = o2$unita, las = 1, border = NA, cex.names = 0.8,
          col = ifelse(o2$unita == "HR", blu, grigio), xlab = "|impact| / pre-treatment RMSE",
          main = paste0("B. Normalised impact: Croatia ", pos_hr, " of 15"), adj = 0, font.main = 1,
          col.main = "#0b0b0b")
  invisible(dev.off())
  cat("\nScritti placebo_spazio_cp111_sintesi.csv e figure/placebo_spazio_cp111.png in", out_dir, "\n")
}

# --- Esecuzione dei passi, in ordine --------------------------------------
esegui_passo(passo_21_placebo_tempo)
esegui_passo(passo_22_placebo_spazio)
esegui_passo(passo_23_placebo_spazio_cp111)
