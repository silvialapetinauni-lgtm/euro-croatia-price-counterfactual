# =====================================================================
# 09_tabella_cv.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.4 (seconda parte): la tabella finale della CV nel formato
# della Tabella 24 del memorandum v2.14 (tab:cvschema), una per TOTAL e una
# per CP111.
#   righe:   benchmark OLS; Bai e Wang pre (divisioni, k = 2); PCR e FarmTreat
#            (gruppi, k scelto dalla CV nello step 2.5, script 10: ogni versione
#            usa il proprio k, letto da output/fase2_cv/scelta_k.csv);
#            Bai e Ng tall-wide; Bai e Ng con ristima (divisioni, k = 2)
#   colonne: h = 1, 12, 36, versione std e nostd
#   celle:   RMSE sul livello per il benchmark, RMSE relativo al benchmark per
#            gli altri metodi; tra parentesi l'errore medio (vero - previsto,
#            punti percentuali: positivo = il metodo sottostima i prezzi)
# Due campioni: tutte le origini e solo le origini fino a giugno 2018 (prima
# che il blocco tall di Bai e Ng contenga l'inflazione 2021-2022; vedi
# docs/fase2_cv/controlli_07_cv_previsioni.md, sezione Bai e Ng).
# CP111 senza le finestre con gennaio 2017 (colonna usata di errori_cv.csv).
#
# Input:  output/fase2_cv/errori_cv.csv   (script 08)
#         output/fase2_cv/scelta_k.csv    (script 10, da lanciare prima di questo)
#         output/fase2_cv/rmse_cv.csv     (script 08, solo per il controllo)
# Output: output/fase2_cv/tabelle/tabella_cv.csv          (celle come nella tabella)
#         output/fase2_cv/tabelle/tabella_cv_numeri.csv   (RMSE, relativo, errore medio)
#         output/fase2_cv/tabelle/tabella_cv_<serie>[_fino_giu2018].tex
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase2_cv")
tab_dir <- file.path(out_dir, "tabelle")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

# k di PCR e FarmTreat: quello scelto dallo script 10, uno per versione
k_cv <- unique(fread(file.path(out_dir, "scelta_k.csv"))[, .(versione, k_scelto)])
if (anyNA(k_cv$k_scelto) || nrow(k_cv) != 2)
  stop("scelta_k.csv non ha un k scelto per ogni versione (PCR e FarmTreat diversi?): decisione di gruppo")
k_di <- setNames(k_cv$k_scelto, k_cv$versione)
fine_sotto    <- as.IDate("2018-06-01")   # ultima origine del sottocampione
metodi <- data.table(
  metodo = c("OLS_benchmark", "BaiWang_pre", "PCR", "FarmTreat", "BaiNg_tw", "BaiNg_ristima"),
  etichetta = c("Benchmark OLS", "Bai e Wang pre",
                "PCR, $k$ della CV", "FarmTreat, $k$ della CV",
                "Bai e Ng tall-wide", "Bai e Ng con ristima"))

err <- fread(file.path(out_dir, "errori_cv.csv"))
err[, data_origine := as.IDate(data_origine)]
err <- err[usata == TRUE & metodo %in% metodi$metodo &
           (!metodo %in% c("PCR", "FarmTreat") | k == k_di[versione])]

# --- RMSE, relativo ed errore medio per campione ---------------------------------
calcola <- function(e, campione) {
  r <- e[, .(n_origini = .N, rmse = sqrt(mean(err_liv^2)), errore_medio = mean(err_liv)),
         by = .(serie, metodo, k, versione, h)]
  b <- r[metodo == "OLS_benchmark", .(serie, versione, h, rmse_bench = rmse)]
  r <- merge(r, b, by = c("serie", "versione", "h"))
  r[, `:=`(rmse_rel = rmse / rmse_bench, rmse_bench = NULL, campione = campione)]
  r
}
num <- rbind(calcola(err, "tutte"), calcola(err[data_origine <= fine_sotto], "fino_giu2018"))
num[, metodo := factor(metodo, metodi$metodo)]
num[, versione := factor(versione, c("std", "nostd"))]
setorder(num, campione, serie, metodo, versione, h)
setcolorder(num, c("campione", "serie", "metodo", "k", "versione", "h", "n_origini"))
fwrite(copy(num)[, `:=`(rmse = round(rmse, 4), rmse_rel = round(rmse_rel, 4),
                        errore_medio = round(errore_medio, 4))],
       file.path(tab_dir, "tabella_cv_numeri.csv"))

# --- Celle: "0,45 (+0,84)" ---------------------------------------------------------
virgola <- function(x, segno = FALSE) {
  s <- formatC(abs(x), format = "f", digits = 2, decimal.mark = ",")
  if (!segno) return(s)
  ifelse(round(x, 2) < 0, paste0("-", s), paste0("+", s))
}
num[, valore := fifelse(metodo == "OLS_benchmark", rmse, rmse_rel)]
num[, cella := paste0(virgola(valore), " (", virgola(errore_medio, TRUE), ")")]
num[, colonna := paste0(versione, "_h", h)]
larga <- dcast(num, campione + serie + metodo ~ colonna, value.var = "cella")
setcolorder(larga, c("campione", "serie", "metodo",
                     paste0(rep(c("std", "nostd"), each = 3), "_h", c(1, 12, 36))))
setorder(larga, campione, serie, metodo)
fwrite(larga, file.path(tab_dir, "tabella_cv.csv"))

# --- LaTeX (booktabs, come le tabelle del memorandum) --------------------------------
cella_tex <- function(x) gsub("\\(-", "($-$", x)
scrivi_tex <- function(s, camp) {
  t <- num[serie == s & campione == camp]
  n <- t[metodo == "OLS_benchmark" & versione == "std"][order(h), n_origini]
  riga <- function(m) {
    v <- t[metodo == m][order(versione, h), cella_tex(cella)]
    if (m == "OLS_benchmark") v <- c(v[1:3], "\\multicolumn{3}{c}{(uguale)}")
    paste(c(metodi[metodo == m, etichetta], v), collapse = " & ")
  }
  nome_camp <- if (camp == "tutte") "tutte le origini" else "solo le origini fino a giugno 2018"
  tex <- c(
    "\\begin{table}[H]", "\\centering", "\\footnotesize", "\\setlength{\\tabcolsep}{3pt}",
    "\\begin{tabular}{lcccccc}", "\\toprule",
    " & \\multicolumn{3}{c}{Standardizzato (principale)} & \\multicolumn{3}{c}{Non standardizzato} \\\\",
    "\\cmidrule(lr){2-4}\\cmidrule(lr){5-7}",
    "Metodo & $h=1$ & $h=12$ & $h=36$ & $h=1$ & $h=12$ & $h=36$ \\\\", "\\midrule",
    paste0(sapply(metodi$metodo, riga), " \\\\"),
    "\\bottomrule", "\\end{tabular}",
    paste0("\\caption{CV della Fase 2, \\texttt{", s, "}, ", nome_camp, " (",
           paste(n, collapse = ", "), " origini a $h = 1, 12, 36$",
           if (s == "CP111") ", senza le finestre che contengono gennaio 2017" else "",
           "). Bai e Wang pre e Bai e Ng alle divisioni con $k = 2$, PCR e FarmTreat ai gruppi. ",
           "Benchmark: RMSE sul livello dei prezzi (punti percentuali); altri metodi: RMSE ",
           "relativo al benchmark (sotto 1 il metodo lo batte). Tra parentesi l'errore medio sul ",
           "livello, osservato meno previsto (positivo: il metodo sottostima i prezzi). $k$ di PCR e ",
           "FarmTreat scelto dalla CV (RMSE di \\texttt{TOTAL} a $h = 12$): $k = ", k_di[["std"]],
           "$ nella versione standardizzata, $k = ", k_di[["nostd"]], "$ in quella non standardizzata.}"),
    paste0("\\label{tab:cv-", tolower(s), if (camp == "tutte") "" else "-fino2018", "}"),
    "\\end{table}")
  f <- paste0("tabella_cv_", s, if (camp == "tutte") "" else "_fino_giu2018", ".tex")
  writeLines(tex, file.path(tab_dir, f))
}
for (s in c("TOTAL", "CP111")) for (camp in c("tutte", "fino_giu2018")) scrivi_tex(s, camp)

# --- Controlli ----------------------------------------------------------------------
# 1. tutte le origini: stessi RMSE di rmse_cv.csv (script 08)
r08 <- fread(file.path(out_dir, "rmse_cv.csv"))
c1 <- merge(num[campione == "tutte", .(serie, metodo = as.character(metodo),
                                       versione = as.character(versione), h, rmse, rmse_rel)],
            r08[, .(serie, metodo, versione, h, k, rmse08 = rmse, rel08 = rmse_rel)],
            by = c("serie", "metodo", "versione", "h"))[
              is.na(k) | fifelse(metodo %in% c("PCR", "FarmTreat"), k == k_di[versione], k == k_bai_wang)]
ok1 <- nrow(c1) == 72 && max(abs(c1$rmse - c1$rmse08)) < 1e-5 && max(abs(c1$rmse_rel - c1$rel08)) < 1e-5
# 2. origini usate (TOTAL 61 / 43; CP111 60, 49, 36 / 42, 31, 18)
n_att <- data.table(campione = rep(c("tutte", "fino_giu2018"), each = 6),
                    serie = rep(rep(c("TOTAL", "CP111"), each = 3), 2), h = rep(c(1, 12, 36), 4),
                    atteso = c(61, 61, 61, 60, 49, 36, 43, 43, 43, 42, 31, 18))
c2 <- merge(unique(num[, .(campione, serie, h, n_origini)]), n_att, by = c("campione", "serie", "h"))
ok2 <- nrow(c2) == 12 && all(c2$n_origini == c2$atteso)
# 3. benchmark uguale nelle due versioni
c3 <- dcast(num[metodo == "OLS_benchmark"], campione + serie + h ~ versione, value.var = "rmse")
ok3 <- all(abs(c3$std - c3$nostd) < 1e-12)
cat("Controlli 09: 1 (= rmse_cv.csv) =", ok1, "| 2 (origini) =", ok2, "| 3 (benchmark std = nostd) =", ok3, "\n")
stopifnot(ok1, ok2, ok3)
