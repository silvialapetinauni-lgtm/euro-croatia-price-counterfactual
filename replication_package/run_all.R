# =============================================================================
# run_all.R
# Runs the whole analysis in one R session: the scripts share the objects they
# create, so they must be run in this order. Results are printed in the console;
# the tables and figures of the paper are written to output/tables and output/figures.
#
# Usage, from the folder that contains this file:  Rscript run_all.R
# (or, in R / RStudio with this folder as working directory:  source("run_all.R"))
# Running time: about 6 minutes.
# =============================================================================

for (script in c("code/01_data.R",               # setup, data, transformations
                 "code/02_cross_validation.R",   # rolling cross-validation on the pre-treatment period
                 "code/03_estimation.R",         # Bai-Wang, Bai-Ng, benchmark OLS, FarmTreat, main results
                 "code/04_placebo.R")) {         # placebo tests in time and in space
  cat("\n=====", script, "=====\n")
  source(script)
}
cat("\nDone. Tables in output/tables, figures in output/figures.\n")
