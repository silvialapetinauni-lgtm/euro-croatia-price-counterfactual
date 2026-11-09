# =====================================================================
# esegui_tutto.R
# L'euro in Croazia e i prezzi al consumo (Machine Learning for Economists)
#
# Esegue tutta l'analisi, dal download dei dati Eurostat ai placebo, nell'ordine
# giusto. Ogni script gira in un processo R (o Python) separato, dalla cartella
# in cui si trova questo file. Se uno script si ferma (per esempio perche' un
# controllo non e' superato), si ferma tutto e viene detto quale.
#
# Uso, dalla cartella consegna/:
#   Rscript esegui_tutto.R
# Tempo: circa 10 minuti (download escluso).
#
# Risultati: data/raw/ (dati scaricati), data/processed/ (dati trasformati),
# output/<fase>/ (tabelle csv, figure png, controlli txt).
#
# Nota sul download: se data/raw/hicp_minr_I25.rds esiste gia', lo script 01
# lo riusa e non riscarica. Eurostat rivede le serie: con un nuovo download i
# numeri possono differire leggermente da quelli del paper (download di ottobre
# 2026).
# =====================================================================

passi <- list(
  # --- Fase 0: pacchetti e cartelle ---
  c("R",      "R/00_setup.R",                                        "pacchetti e cartelle"),
  # --- Fase 1: dati ---
  c("R",      "R/fase1_dati/01_download_hicp.R",                     "download Eurostat (HICP e pesi)"),
  c("R",      "R/fase1_dati/03_trasforma_dati.R",                    "trasformazioni -> data/processed"),
  c("R",      "R/fase1_dati/02_verifica_dati.R",                     "verifica dei dati"),
  c("R",      "R/fase1_dati/06_diagnostiche_fattori.R",              "diagnostiche sui fattori"),
  # --- Fase 1: verifiche che hanno deciso le trasformazioni ---
  c("R",      "R/fase1_scelte_trasformazioni/04_confronto_livelli.R", "gruppi contro divisioni"),
  c("R",      "R/fase1_scelte_trasformazioni/05_cv_dummy_standardizzazione.R", "CV di dummy e standardizzazione"),
  c("python", "python/fase1_scelte_trasformazioni/verifiche_standardizzazione.py", "grafici sulla standardizzazione"),
  c("python", "python/fase1_scelte_trasformazioni/verifiche_stagionalita_dummy.py", "Canova-Hansen e dummy"),
  # --- Fase 2: cross-validation rolling sul pre ---
  c("R",      "R/fase2_cv/07_cv_previsioni.R",                       "previsioni della CV (61 origini)"),
  c("R",      "R/fase2_cv/08_cv_errori.R",                           "errori e RMSE"),
  c("R",      "R/fase2_cv/10_scelta_k.R",                            "scelta di k"),
  c("R",      "R/fase2_cv/09_tabella_cv.R",                          "tabelle della CV"),
  c("R",      "R/fase2_cv/11_lasso_mde.R",                           "lasso ed effetto minimo rilevabile"),
  c("R",      "R/fase2_cv/12_stagionalita_cp111.R",                  "stagionalita' di CP111"),
  # --- Fase 3: stime ---
  c("R",      "R/fase3_stime/13_diagnostica_rho.R",                  "rotazione di Bai e Ng (rho)"),
  c("R",      "R/fase3_stime/14_bai_wang.R",                         "Bai e Wang"),
  c("R",      "R/fase3_stime/15_bai_ng.R",                           "Bai e Ng"),
  c("R",      "R/fase3_stime/16_figure_bai_ng.R",                    "figure di Bai e Ng"),
  c("R",      "R/fase3_stime/17_benchmark_ols.R",                    "benchmark OLS"),
  c("R",      "R/fase3_stime/18_farmtreat.R",                        "FarmTreat"),
  c("R",      "R/fase3_stime/19_tre_numeri.R",                       "tre numeri di sintesi"),
  c("python", "python/fase3_stime/20_persistenza.py",                "gradino o rampa"),
  # --- Fase 4: placebo ---
  c("R",      "R/fase4_robustezza/21_placebo_tempo.R",               "placebo nel tempo"),
  c("R",      "R/fase4_robustezza/22_placebo_spazio.R",              "placebo nello spazio")
)

# Si lavora dalla cartella di questo file (consegna/)
arg  <- grep("^--file=", commandArgs(FALSE), value = TRUE)
base <- if (length(arg)) dirname(normalizePath(sub("^--file=", "", arg))) else getwd()
setwd(base)
stopifnot(file.exists("R/config.R"))

rscript <- file.path(R.home("bin"), "Rscript")
python  <- Sys.getenv("PYTHON", if (nzchar(Sys.which("python3"))) "python3" else "python")
dir.create("output", showWarnings = FALSE)
log_file <- file.path("output", "log_esegui_tutto.txt")
cat("Esecuzione del", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n", file = log_file)

t_tot <- Sys.time()
for (i in seq_along(passi)) {
  p <- passi[[i]]
  cat(sprintf("[%2d/%d] %-60s %s ... ", i, length(passi), p[2], p[3]))
  t0 <- Sys.time()
  esito <- system2(if (p[1] == "R") rscript else python, p[2], stdout = TRUE, stderr = TRUE)
  stato <- attr(esito, "status")
  cat(sprintf("\n===== %s =====\n", p[2]), esito, sep = "\n", file = log_file, append = TRUE)
  if (!is.null(stato) && stato != 0) {
    cat("ERRORE\n\n")
    cat(tail(esito, 20), sep = "\n")
    stop(sprintf("Lo script %s si e' fermato. Dettagli in %s.", p[2], log_file), call. = FALSE)
  }
  cat(sprintf("ok (%s)\n", format(round(Sys.time() - t0, 1))))
}
cat(sprintf("\nFatto in %s. Risultati in output/, registro in %s.\n",
            format(round(Sys.time() - t_tot, 1)), log_file))
