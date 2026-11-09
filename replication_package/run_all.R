# =============================================================================
# run_all.R
# Runs the whole analysis, from the data to the placebo tests, in order.
# Each script runs in a separate R process; if one stops (for example because
# an internal check fails), everything stops and the script is named.
#
# Usage, from the folder that contains this file:
#   Rscript run_all.R
# Running time: about 5 minutes (plus the download if data/raw is empty).
# Results in output/; full log in output/run_all_log.txt.
# =============================================================================

scripts <- c(
  "code/01_data.R",               # data: download, transformations, factor diagnostics
  "code/02_cross_validation.R",   # rolling cross-validation on the pre-treatment period
  "code/03_estimation.R",         # Bai-Wang, Bai-Ng, benchmark OLS, FarmTreat, main results
  "code/04_placebo.R"             # placebo tests in time and in space
)

arg  <- grep("^--file=", commandArgs(FALSE), value = TRUE)
root <- if (length(arg)) dirname(normalizePath(sub("^--file=", "", arg))) else getwd()
setwd(root)
stopifnot(file.exists("code/00_setup.R"))

rscript <- file.path(R.home("bin"), "Rscript")
dir.create("output", showWarnings = FALSE)
log_file <- file.path("output", "run_all_log.txt")
cat("Run of", format(Sys.time(), "%Y-%m-%d %H:%M"), "\n", file = log_file)

t_all <- Sys.time()
for (i in seq_along(scripts)) {
  f <- scripts[i]
  cat(sprintf("[%d/%d] %-30s ... ", i, length(scripts), f))
  t0 <- Sys.time()
  out <- system2(rscript, f, stdout = TRUE, stderr = TRUE)
  status <- attr(out, "status")
  cat(sprintf("\n===== %s =====\n", f), out, sep = "\n", file = log_file, append = TRUE)
  if (!is.null(status) && status != 0) {
    cat("ERROR\n\n")
    cat(tail(out, 25), sep = "\n")
    stop(sprintf("%s stopped. See %s.", f, log_file), call. = FALSE)
  }
  cat(sprintf("done (%s)\n", format(round(Sys.time() - t0, 1))))
}
cat(sprintf("\nFinished in %s. Results in output/, log in %s.\n", format(round(Sys.time() - t_all, 1)), log_file))
