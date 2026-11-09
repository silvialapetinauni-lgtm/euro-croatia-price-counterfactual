# =========================================================================
# esegui_tutto.R
# L'euro in Croazia e i prezzi al consumo (Machine Learning for Economists)
#
# Rifa' tutta l'analisi, dal download dei dati Eurostat ai placebo, lanciando
# in ordine i file delle fasi. Ogni file gira in un processo separato; se uno
# si ferma (per esempio perche' un controllo interno non e' superato), si ferma
# tutto e viene detto quale.
#
# Uso, dalla cartella che contiene questo file:
#   Rscript esegui_tutto.R
# Tempo: circa 10 minuti, piu' il download.
#
# Risultati: data/raw/ (dati scaricati), data/processed/ (dati trasformati),
# output/<fase>/ (tabelle csv, figure png, controlli txt);
# registro completo in output/log_esegui_tutto.txt.
# =========================================================================

file_fasi <- c(
  "01_dati.R",                     # Fase 1: download, trasformazioni, verifica, diagnostiche
  "02_scelte_trasformazioni.R",    # Fase 1: verifiche che hanno deciso le trasformazioni
  "02_scelte_trasformazioni.py",   #         (parte in Python)
  "03_cross_validation.R",         # Fase 2: cross-validation rolling sul pre
  "04_stime.R",                    # Fase 3: stime dei quattro metodi
  "05_persistenza.py",             # Fase 3: gradino o rampa (Python)
  "06_placebo.R"                   # Fase 4: placebo nel tempo e nello spazio
)

# Si lavora dalla cartella di questo file
arg  <- grep("^--file=", commandArgs(FALSE), value = TRUE)
base <- if (length(arg)) dirname(normalizePath(sub("^--file=", "", arg))) else getwd()
setwd(base)
stopifnot(file.exists("00_setup.R"))

rscript <- file.path(R.home("bin"), "Rscript")
python  <- Sys.getenv("PYTHON", if (nzchar(Sys.which("python3"))) "python3" else "python")
dir.create("output", showWarnings = FALSE)
log_file <- file.path("output", "log_esegui_tutto.txt")
cat("Esecuzione del", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n", file = log_file)

t_tot <- Sys.time()
for (i in seq_along(file_fasi)) {
  f <- file_fasi[i]
  cat(sprintf("[%d/%d] %-30s ... ", i, length(file_fasi), f))
  t0 <- Sys.time()
  esito <- system2(if (grepl("\\.py$", f)) python else rscript, f, stdout = TRUE, stderr = TRUE)
  stato <- attr(esito, "status")
  cat(sprintf("\n===== %s =====\n", f), esito, sep = "\n", file = log_file, append = TRUE)
  if (!is.null(stato) && stato != 0) {
    cat("ERRORE\n\n")
    cat(tail(esito, 25), sep = "\n")
    stop(sprintf("%s si e' fermato. Dettagli in %s.", f, log_file), call. = FALSE)
  }
  cat(sprintf("ok (%s)\n", format(round(Sys.time() - t0, 1))))
}
cat(sprintf("\nFatto in %s. Risultati in output/, registro in %s.\n",
            format(round(Sys.time() - t_tot, 1)), log_file))
