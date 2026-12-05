# =====================================================================
# 09_cv_table.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Phase 2, step 2.4 (second part): the final CV table in the format of
# Table 24 of design document v2.14 (tab:cvschema), one for TOTAL and one
# for CP111.
#   rows:    OLS benchmark; Bai and Wang pre (divisions, k = 2); PCR and FarmTreat
#            (groups, k chosen by the CV in step 2.5, script 10: each version
#            uses its own k, read from output/phase2_cv/choose_k.csv);
#            Bai and Ng tall-wide; Bai and Ng with re-estimation (divisions, k = 2)
#   columns: h = 1, 12, 36, std and nostd versions
#   cells:   RMSE on the level for the benchmark, RMSE relative to the benchmark for
#            the other methods; in brackets the mean error (actual - forecast,
#            percentage points: positive = the method underestimates prices)
# Two samples: all origins and only the origins up to June 2018 (before the
# tall block of Bai and Ng contains the 2021-2022 inflation; see
# docs/phase2_cv/checks_07_cv_forecasts.md, Bai and Ng section).
# CP111 without the windows containing January 2017 (column used of cv_errors.csv).
#
# Input:  output/phase2_cv/cv_errors.csv   (script 08)
#         output/phase2_cv/choose_k.csv    (script 10, to be run before this one)
#         output/phase2_cv/cv_rmse.csv     (script 08, for the check only)
# Output: output/phase2_cv/tables/cv_table.csv          (cells as in the table)
#         output/phase2_cv/tables/cv_table_numbers.csv  (RMSE, relative, mean error)
#         output/phase2_cv/tables/cv_table_<series>[_to_jun2018].tex
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "phase2_cv")
tab_dir <- file.path(out_dir, "tables")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

# k of PCR and FarmTreat: the one chosen by script 10, one per version
k_cv <- unique(fread(file.path(out_dir, "choose_k.csv"))[, .(version, k_chosen)])
if (anyNA(k_cv$k_chosen) || nrow(k_cv) != 2)
  stop("choose_k.csv does not have a chosen k for each version (PCR and FarmTreat differ?): group decision")
k_of <- setNames(k_cv$k_chosen, k_cv$version)
end_sub <- as.IDate("2018-06-01")   # last origin of the subsample
methods <- data.table(
  method = c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat", "BaiNg_tw", "BaiNg_reest"),
  label = c("OLS benchmark", "Bai and Wang pre",
            "PCR, CV $k$", "FarmTreat, CV $k$",
            "Bai and Ng tall-wide", "Bai and Ng with re-estimation"))

err <- fread(file.path(out_dir, "cv_errors.csv"))
err[, origin_date := as.IDate(origin_date)]
err <- err[used == TRUE & method %in% methods$method &
           (!method %in% c("PCR", "FarmTreat") | k == k_of[version])]

# --- RMSE, relative and mean error by sample ---------------------------------------
compute <- function(e, smp) {
  r <- e[, .(n_origins = .N, rmse = sqrt(mean(err_level^2)), mean_error = mean(err_level)),
         by = .(series, method, k, version, h)]
  b <- r[method == "OLS_benchmark", .(series, version, h, rmse_bench = rmse)]
  r <- merge(r, b, by = c("series", "version", "h"))
  r[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL, sample = smp)]
  r
}
num <- rbind(compute(err, "all"), compute(err[origin_date <= end_sub], "to_jun2018"))
num[, method := factor(method, methods$method)]
num[, version := factor(version, c("std", "nostd"))]
setorder(num, sample, series, method, version, h)
setcolorder(num, c("sample", "series", "method", "k", "version", "h", "n_origins"))
fwrite(copy(num)[, `:=`(rmse = round(rmse, 4), rmse_rel = round(rmse_rel, 4),
                        mean_error = round(mean_error, 4))],
       file.path(tab_dir, "cv_table_numbers.csv"))

# --- Cells: "0.45 (+0.84)" -----------------------------------------------------------
fmt2 <- function(x, sign = FALSE) {
  s <- formatC(abs(x), format = "f", digits = 2)
  if (!sign) return(s)
  ifelse(round(x, 2) < 0, paste0("-", s), paste0("+", s))
}
num[, value := fifelse(method == "OLS_benchmark", rmse, rmse_rel)]
num[, cell := paste0(fmt2(value), " (", fmt2(mean_error, TRUE), ")")]
num[, column := paste0(version, "_h", h)]
wide <- dcast(num, sample + series + method ~ column, value.var = "cell")
setcolorder(wide, c("sample", "series", "method",
                    paste0(rep(c("std", "nostd"), each = 3), "_h", c(1, 12, 36))))
setorder(wide, sample, series, method)
fwrite(wide, file.path(tab_dir, "cv_table.csv"))

# --- LaTeX (booktabs, like the tables of the design document) ----------------------
cell_tex <- function(x) gsub("\\(-", "($-$", x)
write_tex <- function(s, smp) {
  t <- num[series == s & sample == smp]
  n <- t[method == "OLS_benchmark" & version == "std"][order(h), n_origins]
  row <- function(m) {
    v <- t[method == m][order(version, h), cell_tex(cell)]
    if (m == "OLS_benchmark") v <- c(v[1:3], "\\multicolumn{3}{c}{(same)}")
    paste(c(methods[method == m, label], v), collapse = " & ")
  }
  smp_name <- if (smp == "all") "all origins" else "only the origins up to June 2018"
  tex <- c(
    "\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
    "\\begin{tabular}{lcccccc}", "\\toprule",
    " & \\multicolumn{3}{c}{Standardised (main)} & \\multicolumn{3}{c}{Not standardised} \\\\",
    "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
    "Method & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
    paste0(sapply(methods$method, row), " \\\\"),
    "\\bottomrule", "\\end{tabular}",
    paste0("\\caption{Phase 2 CV, \\texttt{", s, "}, ", smp_name, " (",
           paste(n, collapse = ", "), " origins at $h = 1, 12, 36$",
           if (s == "CP111") ", without the windows containing January 2017" else "",
           "). Bai and Wang pre and Bai and Ng on the divisions with $k = 2$, PCR and FarmTreat on the groups. ",
           "Benchmark: RMSE on the price level (percentage points); other methods: RMSE ",
           "relative to the benchmark (below 1 the method beats it). In brackets the mean error on the ",
           "level, observed minus forecast (positive: the method underestimates prices). $k$ of PCR and ",
           "FarmTreat chosen by the CV (RMSE of \\texttt{TOTAL} at $h = 12$): $k = ", k_of[["std"]],
           "$ in the standardised version, $k = ", k_of[["nostd"]], "$ in the non-standardised one.}"),
    paste0("\\label{tab:cv-", tolower(s), if (smp == "all") "" else "-to2018", "}"),
    "\\end{table}")
  f <- paste0("cv_table_", s, if (smp == "all") "" else "_to_jun2018", ".tex")
  writeLines(tex, file.path(tab_dir, f))
}
for (s in c("TOTAL", "CP111")) for (smp in c("all", "to_jun2018")) write_tex(s, smp)

# --- Checks -------------------------------------------------------------------------
# 1. all origins: same RMSE as cv_rmse.csv (script 08)
r08 <- fread(file.path(out_dir, "cv_rmse.csv"))
c1 <- merge(num[sample == "all", .(series, method = as.character(method),
                                   version = as.character(version), h, rmse, rmse_rel)],
            r08[, .(series, method, version, h, k, rmse08 = rmse, rel08 = rmse_rel)],
            by = c("series", "method", "version", "h"))[
              is.na(k) | fifelse(method %in% c("PCR", "FarmTreat"), k == k_of[version], k == k_bai_wang)]
ok1 <- nrow(c1) == 72 && max(abs(c1$rmse - c1$rmse08)) < 1e-5 && max(abs(c1$rmse_rel - c1$rel08)) < 1e-5
# 2. origins used (TOTAL 61 / 43; CP111 60, 49, 36 / 42, 31, 18)
n_exp <- data.table(sample = rep(c("all", "to_jun2018"), each = 6),
                    series = rep(rep(c("TOTAL", "CP111"), each = 3), 2), h = rep(c(1, 12, 36), 4),
                    expected = c(61, 61, 61, 60, 49, 36, 43, 43, 43, 42, 31, 18))
c2 <- merge(unique(num[, .(sample, series, h, n_origins)]), n_exp, by = c("sample", "series", "h"))
ok2 <- nrow(c2) == 12 && all(c2$n_origins == c2$expected)
# 3. benchmark equal in the two versions
c3 <- dcast(num[method == "OLS_benchmark"], sample + series + h ~ version, value.var = "rmse")
ok3 <- all(abs(c3$std - c3$nostd) < 1e-12)
cat("Checks 09: 1 (= cv_rmse.csv) =", ok1, "| 2 (origins) =", ok2, "| 3 (benchmark std = nostd) =", ok3, "\n")
stopifnot(ok1, ok2, ok3)
