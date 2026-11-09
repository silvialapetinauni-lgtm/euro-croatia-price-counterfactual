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

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "fase4_robustezza")
dir.create(file.path(out_dir, "figure"), recursive = TRUE, showWarnings = FALSE)
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

# --- farmtreat() da 18_farmtreat.R (solo la definizione) -------------------------------
f18 <- new.env()
for (x in parse("R/fase3_stime/18_farmtreat.R", keep.source = FALSE)) {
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
