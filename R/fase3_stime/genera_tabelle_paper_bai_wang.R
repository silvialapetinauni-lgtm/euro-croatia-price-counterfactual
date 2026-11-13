# =====================================================================
# genera_tabelle_paper_bai_wang.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Tabelle, numeri del testo e figure della sezione del paper sullo step 3.1
# (Sezione 5.3 e Appendice C.3 del paper finale), generati dai CSV di 14_bai_wang.R:
# nessun numero e' ricopiato a mano. Non stima nulla.
#
# Input:  output/fase3_stime/bai_wang_{sintesi,mensile}.csv
#         output/fase2_cv/tabelle/mde.csv (effetto minimo rilevabile a 36 mesi)
# Output: output/fase3_stime/paper_bai_wang/
#           tab_totale_std.tex, tab_totale_nostd.tex, tab_impatto.tex,
#           numeri.tex (macro \bw... usate nel testo),
#           fig_bw_tau_std.png, fig_bw_tau_nostd.png
#         Le figure sono le Figure 2 e 9 del paper (la Figura 2 vi e' impaginata
#         con i pannelli affiancati); i file .tex servono da riferimento per
#         ricontrollare i numeri della Tabella 10 e delle Sezioni 5.3 e C.3.
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)

out_dir <- file.path("output", "fase3_stime", "paper_bai_wang")
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

s <- fread(file.path("output", "fase3_stime", "bai_wang_sintesi.csv"))
m <- fread(file.path("output", "fase3_stime", "bai_wang_mensile.csv"))
m[, mese := as.Date(mese)]
mde <- fread(file.path("output", "fase2_cv", "tabelle", "mde.csv"))
stopifnot(nrow(m) == 72, nrow(s) == 14)

# --- Formati ------------------------------------------------------------------------
num <- function(x, d = 3) {
  out <- formatC(x, format = "f", digits = d)
  out <- sub("^-", "\\\\ensuremath{-}", out)
  ifelse(is.na(x), "--", out)
}
pval <- function(p) ifelse(p < 0.001, "\\ensuremath{<}0.001", num(p, 3))
ci <- function(lo, hi) sprintf("[%s, %s]", num(lo), num(hi))
riga <- function(...) paste(paste(..., sep = " & "), "\\\\")
q <- function(v, nome, sr = "TOTAL") {
  r <- s[versione == v & quantita == nome & serie == sr]
  stopifnot(nrow(r) == 1)
  r
}
nota <- function(r, campo) as.numeric(sub(paste0(".*", campo, " ([-0-9.e]+).*"), "\\1", r$nota))

# --- Tabella a): TOTAL, una per versione ----------------------------------------
tab_totale <- function(v) {
  lab <- if (v == "std") "standardised" else "non-standardised"
  am <- q(v, "effetto_medio_36_mesi")
  da <- q(v, "diff_costante_a1_meno_a0")
  ch <- q(v, "chow_F_gen2023")
  sc <- q(v, "sola_costante_dummy_post")
  k1m <- q(v, "k1_effetto_medio_36_mesi")
  k1a <- q(v, "k1_diff_costante_a1_meno_a0")
  df <- as.integer(regmatches(ch$nota, gregexpr("[0-9]+", ch$nota))[[1]])
  c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
    "\\begin{tabular}{lccccc}", "\\toprule",
    riga("", "Estimate", "s.e.", "95\\% CI", "Statistic", "$p$-value"), "\\midrule",
    riga("Average effect over 36 months, $\\bar\\tau^*$", num(am$stima), num(am$se),
         ci(am$ic_inf, am$ic_sup), sprintf("$z = %s$", num(am$statistica, 2)), pval(am$p_value)),
    riga("Constant shift, $\\hat a(1) - \\hat a(0)$", num(da$stima), num(da$se),
         ci(da$ic_inf, da$ic_sup), sprintf("$t = %s$", num(da$statistica, 2)), pval(da$p_value)),
    riga(sprintf("Chow test, break in Jan.~2023, $F(%d, %d)$", df[1], df[2]), "--", "--", "--",
         sprintf("$F = %s$", num(ch$statistica, 2)), pval(ch$p_value)),
    riga("Constant-only version, post dummy", num(sc$stima), num(sc$se),
         ci(sc$ic_inf, sc$ic_sup), sprintf("$z = %s$", num(sc$statistica, 2)), pval(sc$p_value)),
    "\\midrule",
    riga("$k = 1$: average effect over 36 months", num(k1m$stima), "--", "--", "--", "--"),
    riga("$k = 1$: constant shift, $\\hat a(1) - \\hat a(0)$", num(k1a$stima), "--", "--", "--", "--"),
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

# --- Tabella b): test all'impatto ----------------------------------------------------
tab_impatto <- function() {
  righe <- vapply(c("TOTAL", "CP111"), function(sr) {
    r <- q("std", "impatto_gen2023", sr)
    n <- as.integer(sub(".*\\(([0-9]+) errori\\).*", "\\1", r$nota))
    riga(sprintf("\\texttt{%s}", sr), num(nota(r, "osservato")), num(nota(r, "controfattuale")),
         num(r$stima), sprintf("%s (%d)", num(nota(r, "RMSE CV h=1")), n), num(nota(r, "soglia")),
         num(r$statistica, 2), sprintf("%s $= %d/%d$", num(r$p_value, 3), round(r$p_value * (n + 1)), n + 1))
  }, character(1))
  c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
    "\\begin{tabular}{lccccccc}", "\\toprule",
    riga("Series", "Observed", "Counterfactual", "Effect", "RMSE$_{\\text{CV}}$ (errors)",
         "Threshold", "$t$", "Empirical $p$"), "\\midrule", righe,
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

writeLines(tab_totale("std"),   file.path(out_dir, "tab_totale_std.tex"))
writeLines(tab_totale("nostd"), file.path(out_dir, "tab_totale_nostd.tex"))
writeLines(tab_impatto(),       file.path(out_dir, "tab_impatto.tex"))

# --- Numeri usati nel testo (macro) --------------------------------------------------
mac <- character(0)
def <- function(nome, valore) mac <<- c(mac, sprintf("\\newcommand{\\%s}{%s}", nome, valore))
for (v in c("std", "nostd")) {
  V <- if (v == "std") "Std" else "Nostd"
  am <- q(v, "effetto_medio_36_mesi"); da <- q(v, "diff_costante_a1_meno_a0")
  ch <- q(v, "chow_F_gen2023");        sc <- q(v, "sola_costante_dummy_post")
  def(paste0("bwAvg", V), num(am$stima));       def(paste0("bwAvgSe", V), num(am$se))
  def(paste0("bwAvgCi", V), ci(am$ic_inf, am$ic_sup)); def(paste0("bwAvgP", V), pval(am$p_value))
  def(paste0("bwDa", V), num(da$stima));        def(paste0("bwDaT", V), num(da$statistica, 2))
  def(paste0("bwDaP", V), pval(da$p_value))
  def(paste0("bwChowF", V), num(ch$statistica, 2)); def(paste0("bwChowP", V), pval(ch$p_value))
  def(paste0("bwSc", V), num(sc$stima));        def(paste0("bwScP", V), pval(sc$p_value))
  def(paste0("bwKoneAvg", V), num(q(v, "k1_effetto_medio_36_mesi")$stima))
  def(paste0("bwKoneDa", V), num(q(v, "k1_diff_costante_a1_meno_a0")$stima))
  vf <- nota(am, "var_f =")
  def(paste0("bwVf", V), sprintf("\\ensuremath{%.1f \\times 10^{%d}}", vf / 10^floor(log10(vf)), floor(log10(vf))))
  def(paste0("bwVreg", V), num(nota(am, "var_reg ="), 5))
  x <- m[versione == v]
  def(paste0("bwTauMin", V), num(min(x$tau_star))); def(paste0("bwTauMax", V), num(max(x$tau_star)))
  def(paste0("bwMesiPos", V), x[ic_inf > 0, .N]);   def(paste0("bwMesiNeg", V), x[ic_sup < 0, .N])
}
for (sr in c("TOTAL", "CP111")) {
  r <- q("std", "impatto_gen2023", sr)
  S <- if (sr == "TOTAL") "Total" else "Cp"
  def(paste0("bwImp", S), num(r$stima)); def(paste0("bwImpT", S), num(r$statistica, 2))
  def(paste0("bwImpP", S), num(r$p_value, 3)); def(paste0("bwImpSoglia", S), num(nota(r, "soglia")))
}
mde36 <- mde[versione == "std" & serie == "TOTAL" & metodo == "BaiWang_pre" & campione == "tutte" & h == 36, mde]
stopifnot(length(mde36) == 1)
def("bwMdeTrentasei", num(mde36, 1))
writeLines(c("% Generato da R/fase3_stime/genera_tabelle_paper_bai_wang.R: non modificare a mano", mac),
           file.path(out_dir, "numeri.tex"))

# --- Figure: tau*_t con IC 95% (a) e scomposizione (b) -------------------------------
col_tau <- "#2a78d6"; col_banda <- "#cde2fb"; col_cost <- "#eb6834"
ink <- "#3d3d3a"; muted <- "#8a8984"; grid <- "#e6e5e0"
figura <- function(v) {
  x <- m[versione == v][order(mese)]
  png(file.path(out_dir, sprintf("fig_bw_tau_%s.png", v)), width = 7, height = 6.2, units = "in",
      res = 200, pointsize = 10)
  par(mfrow = c(2, 1), mar = c(3, 4.2, 2.4, 1), mgp = c(2.6, 0.6, 0), tcl = -0.25,
      col.axis = ink, col.lab = ink, fg = muted, las = 1)
  tick <- seq(as.Date("2023-01-01"), as.Date("2025-10-01"), by = "3 months")
  asse_x <- function() axis(1, at = tick, labels = format(tick, "%b %Y"), cex.axis = 0.8)
  griglia <- function(yl) abline(h = pretty(yl), col = grid, lwd = 0.8)

  spazio <- function(yl) c(yl[1], yl[2] + 0.3 * diff(yl))   # spazio per la legenda in alto
  yl <- spazio(range(x$ic_inf, x$ic_sup, 0))
  plot(x$mese, x$tau_star, type = "n", ylim = yl, xaxt = "n", xlab = "",
       ylab = "pp per month", main = "", bty = "n")
  griglia(yl)
  polygon(c(x$mese, rev(x$mese)), c(x$ic_inf, rev(x$ic_sup)), col = col_banda, border = NA)
  abline(h = 0, col = muted, lwd = 1)
  lines(x$mese, x$tau_star, col = col_tau, lwd = 2)
  points(x$mese, x$tau_star, col = col_tau, pch = 16, cex = 0.7)
  asse_x()
  title(main = "(a) Systematic effect with 95% interval",
        adj = 0, font.main = 1, cex.main = 1, col.main = ink)
  legend("topleft", c("systematic effect", "95% interval"), col = c(col_tau, col_banda),
         lwd = c(2, 8), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)

  yl <- spazio(range(x$parte_costante, x$parte_caricamenti, 0))
  plot(x$mese, x$parte_caricamenti, type = "n", ylim = yl, xaxt = "n", xlab = "",
       ylab = "pp per month", main = "", bty = "n")
  griglia(yl)
  abline(h = 0, col = muted, lwd = 1)
  lines(x$mese, x$parte_costante, col = col_cost, lwd = 2, lty = 2)
  lines(x$mese, x$parte_caricamenti, col = col_tau, lwd = 2)
  points(x$mese, x$parte_caricamenti, col = col_tau, pch = 16, cex = 0.7)
  asse_x()
  title(main = "(b) Decomposition: constant part and loadings part",
        adj = 0, font.main = 1, cex.main = 1, col.main = ink)
  legend("topleft", c("constant part", "loadings part"), col = c(col_cost, col_tau),
         lwd = 2, lty = c(2, 1), bty = "n", cex = 0.85, text.col = ink, horiz = TRUE)
  invisible(dev.off())
}
figura("std")
figura("nostd")
cat("Scritti in", out_dir, ":", paste(list.files(out_dir), collapse = ", "), "\n")
