# =====================================================================
# make_paper_tables_bai_wang.R
# Project: the euro in Croatia and consumer prices (ML for Economists)
#
# Tables, numbers in the text and figures of the paper section on step 3.1
# (Section 5.3 and Appendix C.3 of the final paper), generated from the CSVs of
# 14_bai_wang.R: no number is copied by hand. It estimates nothing.
#
# Input:  output/phase3_estimation/bai_wang_{summary,monthly}.csv
#         output/phase2_cv/tables/mde.csv (minimum detectable effect at 36 months)
# Output: output/phase3_estimation/paper_bai_wang/
#           tab_total_std.tex, tab_total_nostd.tex, tab_impact.tex,
#           numbers.tex (\bw... macros used in the text),
#           fig_bw_tau_std.png, fig_bw_tau_nostd.png
#         The figures are Figures 2 and 9 of the paper (Figure 2 is laid out
#         there with the panels side by side); the .tex files serve as a reference
#         to double-check the numbers of Table 10 and of Sections 5.3 and C.3.
# Run from the repository root. Time: a few seconds.
# =====================================================================

library(data.table)

out_dir <- file.path("output", "phase3_estimation", "paper_bai_wang")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

s <- fread(file.path("output", "phase3_estimation", "bai_wang_summary.csv"))
m <- fread(file.path("output", "phase3_estimation", "bai_wang_monthly.csv"))
m[, month := as.Date(month)]
mde <- fread(file.path("output", "phase2_cv", "tables", "mde.csv"))
stopifnot(nrow(m) == 72, nrow(s) == 14)

# --- Formats ------------------------------------------------------------------------
num <- function(x, d = 3) {
  out <- formatC(x, format = "f", digits = d)
  out <- sub("^-", "\\\\ensuremath{-}", out)
  ifelse(is.na(x), "--", out)
}
pval <- function(p) ifelse(p < 0.001, "\\ensuremath{<}0.001", num(p, 3))
ci <- function(lo, hi) sprintf("[%s, %s]", num(lo), num(hi))
row <- function(...) paste(paste(..., sep = " & "), "\\\\")
q <- function(v, name, sr = "TOTAL") {
  r <- s[version == v & quantity == name & series == sr]
  stopifnot(nrow(r) == 1)
  r
}
note <- function(r, field) as.numeric(sub(paste0(".*", field, " ([-0-9.e]+).*"), "\\1", r$note))

# --- Table a): TOTAL, one per version ----------------------------------------
tab_total <- function(v) {
  lab <- if (v == "std") "standardised" else "non-standardised"
  am <- q(v, "avg_effect_36_months")
  da <- q(v, "diff_intercept_a1_minus_a0")
  ch <- q(v, "chow_F_jan2023")
  sc <- q(v, "intercept_only_post_dummy")
  k1m <- q(v, "k1_avg_effect_36_months")
  k1a <- q(v, "k1_diff_intercept_a1_minus_a0")
  df <- as.integer(regmatches(ch$note, gregexpr("[0-9]+", ch$note))[[1]])
  c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
    "\\begin{tabular}{lccccc}", "\\toprule",
    row("", "Estimate", "s.e.", "95\\% CI", "Statistic", "$p$-value"), "\\midrule",
    row("Average effect over 36 months, $\\bar\\tau^*$", num(am$estimate), num(am$se),
         ci(am$ci_low, am$ci_high), sprintf("$z = %s$", num(am$statistic, 2)), pval(am$p_value)),
    row("Constant shift, $\\hat a(1) - \\hat a(0)$", num(da$estimate), num(da$se),
         ci(da$ci_low, da$ci_high), sprintf("$t = %s$", num(da$statistic, 2)), pval(da$p_value)),
    row(sprintf("Chow test, break in Jan.~2023, $F(%d, %d)$", df[1], df[2]), "--", "--", "--",
         sprintf("$F = %s$", num(ch$statistic, 2)), pval(ch$p_value)),
    row("Constant-only version, post dummy", num(sc$estimate), num(sc$se),
         ci(sc$ci_low, sc$ci_high), sprintf("$z = %s$", num(sc$statistic, 2)), pval(sc$p_value)),
    "\\midrule",
    row("$k = 1$: average effect over 36 months", num(k1m$estimate), "--", "--", "--", "--"),
    row("$k = 1$: constant shift, $\\hat a(1) - \\hat a(0)$", num(k1a$estimate), "--", "--", "--", "--"),
    "\\bottomrule", "\\end{tabular}",
    sprintf(paste0(
      "\\caption{Bai and Wang, \\texttt{TOTAL}, %s version: effects on monthly inflation ",
      "(percentage points per month), divisions panel, $k = 2$. Pre: Jan.~2005--Dec.~2022 (216 months); ",
      "post: Jan.~2023--Dec.~2025 (36 months). Standard errors: Newey--West (Bartlett) HAC, ",
      "$L = 4$ (pre), $3$ (post), $4$ (full sample, constant-only version); for $\\bar\\tau^*$ they include ",
      "the factor-estimation term. 95\\%% intervals and $p$-values from the normal distribution, except ",
      "the Chow test ($F$ distribution). Constant-only version: one regression over Jan.~2005--Dec.~2025 ",
      "of $y_t$ on $(1, \\hat f_t, \\mathbf{1}\\{t \\ge \\text{Jan.~2023}\\})$. ",
      "$k = 1$: robustness, point estimates only.}"), lab),
    sprintf("\\label{tab:bw-total-%s}", v), "\\end{table}")
}

# --- Table b): impact test ----------------------------------------------------
tab_impact <- function() {
  rows <- vapply(c("TOTAL", "CP111"), function(sr) {
    r <- q("std", "impact_jan2023", sr)
    n <- as.integer(sub(".*\\(([0-9]+) errors\\).*", "\\1", r$note))
    row(sprintf("\\texttt{%s}", sr), num(note(r, "observed")), num(note(r, "counterfactual")),
         num(r$estimate), sprintf("%s (%d)", num(note(r, "CV RMSE h=1")), n), num(note(r, "threshold")),
         num(r$statistic, 2), sprintf("%s $= %d/%d$", num(r$p_value, 3), round(r$p_value * (n + 1)), n + 1))
  }, character(1))
  c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
    "\\begin{tabular}{lccccccc}", "\\toprule",
    row("Series", "Observed", "Counterfactual", "Effect", "RMSE$_{\\text{CV}}$ (errors)",
         "Threshold", "$t$", "Empirical $p$"), "\\midrule", rows,
    "\\bottomrule", "\\end{tabular}",
    paste0("\\caption{Impact test with Bai and Wang, January 2023, standardised version: robustness of ",
           "the main impact test, which uses FarmTreat. Counterfactual $\\hat a(0) + \\hat\\lambda(0)'\\hat f_t$ ",
           "(for \\texttt{CP111} the pre regression includes the January 2017 impulse); effect = observed ",
           "$-$ counterfactual, in percentage points. RMSE$_{\\text{CV}}$: root mean squared error at $h = 1$ of ",
           "the Phase~2 cross-validation of Bai and Wang (\\texttt{CP111} without the window containing ",
           "January 2017). Threshold $= 1.96 \\times \\text{RMSE}_{\\text{CV}}$; $t$ = effect / ",
           "RMSE$_{\\text{CV}}$; empirical $p = (1 + \\#\\{|e| \\ge |\\text{effect}|\\}) / (n + 1)$ over the ",
           "$n$ cross-validation errors.}"),
    "\\label{tab:bw-impact}", "\\end{table}")
}

writeLines(tab_total("std"),   file.path(out_dir, "tab_total_std.tex"))
writeLines(tab_total("nostd"), file.path(out_dir, "tab_total_nostd.tex"))
writeLines(tab_impact(),       file.path(out_dir, "tab_impact.tex"))

# --- Numbers used in the text (macros) --------------------------------------------------
mac <- character(0)
def <- function(name, value) mac <<- c(mac, sprintf("\\newcommand{\\%s}{%s}", name, value))
for (v in c("std", "nostd")) {
  V <- if (v == "std") "Std" else "Nostd"
  am <- q(v, "avg_effect_36_months"); da <- q(v, "diff_intercept_a1_minus_a0")
  ch <- q(v, "chow_F_jan2023");        sc <- q(v, "intercept_only_post_dummy")
  def(paste0("bwAvg", V), num(am$estimate));       def(paste0("bwAvgSe", V), num(am$se))
  def(paste0("bwAvgCi", V), ci(am$ci_low, am$ci_high)); def(paste0("bwAvgP", V), pval(am$p_value))
  def(paste0("bwDa", V), num(da$estimate));        def(paste0("bwDaT", V), num(da$statistic, 2))
  def(paste0("bwDaP", V), pval(da$p_value))
  def(paste0("bwChowF", V), num(ch$statistic, 2)); def(paste0("bwChowP", V), pval(ch$p_value))
  def(paste0("bwSc", V), num(sc$estimate));        def(paste0("bwScP", V), pval(sc$p_value))
  def(paste0("bwKoneAvg", V), num(q(v, "k1_avg_effect_36_months")$estimate))
  def(paste0("bwKoneDa", V), num(q(v, "k1_diff_intercept_a1_minus_a0")$estimate))
  vf <- note(am, "var_f =")
  def(paste0("bwVf", V), sprintf("\\ensuremath{%.1f \\times 10^{%d}}", vf / 10^floor(log10(vf)), floor(log10(vf))))
  def(paste0("bwVreg", V), num(note(am, "var_reg ="), 5))
  x <- m[version == v]
  def(paste0("bwTauMin", V), num(min(x$tau_star))); def(paste0("bwTauMax", V), num(max(x$tau_star)))
  def(paste0("bwMonthsPos", V), x[ci_low > 0, .N]);   def(paste0("bwMonthsNeg", V), x[ci_high < 0, .N])
}
for (sr in c("TOTAL", "CP111")) {
  r <- q("std", "impact_jan2023", sr)
  S <- if (sr == "TOTAL") "Total" else "Cp"
  def(paste0("bwImp", S), num(r$estimate)); def(paste0("bwImpT", S), num(r$statistic, 2))
  def(paste0("bwImpP", S), num(r$p_value, 3)); def(paste0("bwImpThreshold", S), num(note(r, "threshold")))
}
mde36 <- mde[version == "std" & series == "TOTAL" & method == "BaiWang_pre" & sample == "all" & h == 36, mde]
stopifnot(length(mde36) == 1)
def("bwMdeThirtySix", num(mde36, 1))
writeLines(c("% Generated by R/phase3_estimation/make_paper_tables_bai_wang.R: do not edit by hand", mac),
           file.path(out_dir, "numbers.tex"))

# --- Figures: tau*_t with 95% CI (a) and decomposition (b) -------------------------------
col_tau <- "#2a78d6"; col_band <- "#cde2fb"; col_int <- "#eb6834"
ink <- "#3d3d3a"; muted <- "#8a8984"; grid <- "#e6e5e0"
figure <- function(v) {
  x <- m[version == v][order(month)]
  png(file.path(out_dir, sprintf("fig_bw_tau_%s.png", v)), width = 7, height = 6.2, units = "in",
      res = 200, pointsize = 10)
  par(mfrow = c(2, 1), mar = c(3, 4.2, 2.4, 1), mgp = c(2.6, 0.6, 0), tcl = -0.25,
      col.axis = ink, col.lab = ink, fg = muted, las = 1)
  tick <- seq(as.Date("2023-01-01"), as.Date("2025-10-01"), by = "3 months")
  x_axis <- function() axis(1, at = tick, labels = format(tick, "%b %Y"), cex.axis = 0.8)
  gridlines <- function(yl) abline(h = pretty(yl), col = grid, lwd = 0.8)

  room <- function(yl) c(yl[1], yl[2] + 0.3 * diff(yl))   # room for the legend at the top
  yl <- room(range(x$ci_low, x$ci_high, 0))
  plot(x$month, x$tau_star, type = "n", ylim = yl, xaxt = "n", xlab = "",
       ylab = "pp per month", main = "", bty = "n")
  gridlines(yl)
  polygon(c(x$month, rev(x$month)), c(x$ci_low, rev(x$ci_high)), col = col_band, border = NA)
  abline(h = 0, col = muted, lwd = 1)
  lines(x$month, x$tau_star, col = col_tau, lwd = 2)
  points(x$month, x$tau_star, col = col_tau, pch = 16, cex = 0.7)
  x_axis()
  title(main = "(a) Systematic effect with 95% interval",
        adj = 0, font.main = 1, cex.main = 1, col.main = ink)
  legend("topleft", c("systematic effect", "95% interval"), col = c(col_tau, col_band),
         lwd = c(2, 8), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)

  yl <- room(range(x$intercept_part, x$loadings_part, 0))
  plot(x$month, x$loadings_part, type = "n", ylim = yl, xaxt = "n", xlab = "",
       ylab = "pp per month", main = "", bty = "n")
  gridlines(yl)
  abline(h = 0, col = muted, lwd = 1)
  lines(x$month, x$intercept_part, col = col_int, lwd = 2, lty = 2)
  lines(x$month, x$loadings_part, col = col_tau, lwd = 2)
  points(x$month, x$loadings_part, col = col_tau, pch = 16, cex = 0.7)
  x_axis()
  title(main = "(b) Decomposition: constant part and loadings part",
        adj = 0, font.main = 1, cex.main = 1, col.main = ink)
  legend("topleft", c("constant part", "loadings part"), col = c(col_int, col_tau),
         lwd = 2, lty = c(2, 1), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)
  invisible(dev.off())
}
figure("std")
figure("nostd")
cat("Written in", out_dir, ":", paste(list.files(out_dir), collapse = ", "), "\n")
