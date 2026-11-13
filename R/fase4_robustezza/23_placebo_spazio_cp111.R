# =====================================================================
# 23_placebo_spazio_cp111.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 4, step 4.2b: placebo nello spazio sull'impatto di CP111 (regola in
# docs/scelte_cv.md, sezione 11, scritta prima di questo script).
# USATO nel paper (decisione del gruppo del 9 novembre 2026) come controllo del
# risultato su CP111, non come test. Da dichiarare: la decisione di farlo e'
# arrivata dopo aver visto i risultati di TOTAL, e quella di usarlo dopo aver
# visto il suo risultato.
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

library(data.table)
library(glmnet)
source("R/config.R")

out_dir <- file.path(path_output, "fase4_robustezza")
dir.create(file.path(out_dir, "figure"), recursive = TRUE, showWarnings = FALSE)
leggi <- function(...) as.data.table(readRDS(file.path(path_processed, ...)))

f18 <- new.env()
for (x in parse("R/fase3_stime/18_farmtreat.R", keep.source = FALSE)) {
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
    "USATO nel paper come controllo, deciso il 9/11/2026 dopo aver visto il risultato ",
    "(scelte_cv.md, sezione 11)\n\n", sep = "")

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
