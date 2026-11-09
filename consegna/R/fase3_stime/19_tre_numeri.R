# =====================================================================
# 19_tre_numeri.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 3, step 3.5: i tre numeri di sintesi (memorandum v2.15, Sez. 9
# "Esiti croati" e "Dall'effetto sull'inflazione all'effetto sul livello";
# scelte in docs/scelte_cv.md, sezioni 1, 2, 4, 5, 7 e 8). Versione std,
# punti percentuali sul livello dei prezzi.
#
# TOTAL
#   A. impatto a gennaio 2023 (test principale, sezione 5):
#      FarmTreat k = 14; t = effetto / RMSE a h = 1 della CV;
#      p empirico = (1 + #{|e| >= |effetto|}) / (n + 1), n = 61 errori;
#      robustezza: benchmark OLS e Bai e Wang pre, ciascuno con i suoi errori;
#      confronto: Bai e Ng (ristima e tall-wide) solo se rho2 >= 0,71, solo
#      l'effetto, senza test (sezione 7.1: "impatto come confronto").
#   B. cumulato a dicembre 2023 e C. a dicembre 2025: FarmTreat, con banda e
#      p-value dei blocchi di 36 mesi di residui del pre (gia' calcolati da
#      18_farmtreat.R, sezione 8; qui non si ricalcolano).
#   D. effetto medio sui 36 mesi di Bai e Wang e Bai e Ng con il loro
#      intervallo, come gia' prodotti da 14_bai_wang.R e 15_bai_ng.R
#      (non si usano per il cumulato).
# CP111
#   impatto a gennaio 2023 (sezione 4), come per TOTAL con n = 60 errori (senza
#   la finestra con gennaio 2017); robustezza OLS e Bai e Wang.
#   Cumulato solo descrittivo, per l'appendice: percorso di FarmTreat (k = 14,
#   std). 18_farmtreat.R per CP111 salva solo l'impatto, quindi il percorso si
#   ricalcola qui con la stessa funzione farmtreat() e gli stessi dati dello
#   script 18 (presi dal suo codice, non riscritti), con il controllo che il
#   mese di gennaio 2023 coincida con farmtreat_sintesi.csv. Nessuna banda.
#
# Nessuna stima nuova per TOTAL: tutto si legge dagli output di 14, 15, 17, 18
# e dagli errori della CV dello script 08. Niente altra inferenza.
#
# Controlli (se uno fallisce lo script si ferma):
#   1. errori della CV a h = 1: 61 per TOTAL, 60 per CP111 (esclusa solo
#      l'origine di dicembre 2016, con h = 1 a gennaio 2017), per ogni metodo;
#   2. RMSE ricalcolato dagli errori = rmse_cv.csv;
#   3. soglie 1,96 x RMSE = scaletta (0,47 / 0,51 / 0,46; 0,65 / 0,72 / 0,66)
#      entro 0,006 punti (Bai e Wang su TOTAL: 0,455);
#   4. t e p di FarmTreat e Bai e Wang = quelli gia' salvati da 18 e 14;
#   5. cumulato di FarmTreat = somma degli effetti mensili; dicembre 2023 e
#      dicembre 2025 = farmtreat_sintesi.csv;
#   6. rho2 (TOTAL std) letto da diagnostica_rho.csv, per la regola di Bai e Ng;
#   7. CP111: gennaio 2023 del percorso ricalcolato = impatto di 18_farmtreat.R.
#
# Input:  output/fase2_cv/errori_cv.csv, output/fase2_cv/rmse_cv.csv
#         output/fase3_stime/farmtreat_{mensile,sintesi}.csv  (18_farmtreat.R)
#         output/fase3_stime/bai_wang_sintesi.csv             (14_bai_wang.R)
#         output/fase3_stime/bai_ng_sintesi.csv               (15_bai_ng.R)
#         output/fase3_stime/benchmark_ols_mensile.csv        (17_benchmark_ols.R)
#         output/fase3_stime/diagnostica_rho.csv              (13_diagnostica_rho.R)
#         R/fase3_stime/18_farmtreat.R (funzione e dati, solo per il percorso di CP111)
# Output: output/fase3_stime/tre_numeri_sintesi.csv
#         output/fase3_stime/tre_numeri_cumulati.csv
#         output/fase3_stime/controlli_19_tre_numeri.txt
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase3_stime")
cv_dir  <- file.path(path_output, "fase2_cv")
leggi_out <- function(f) fread(file.path(out_dir, f))
z975 <- qnorm(0.975)                         # come in 14_bai_wang.R e 18_farmtreat.R
k_ft <- 14L                                  # FarmTreat std (scelte_cv.md, sezione 1)
gen23 <- as.Date("2023-01-01")

# --- Input ------------------------------------------------------------------------------------
errori <- fread(file.path(cv_dir, "errori_cv.csv"))
rmse_cv <- fread(file.path(cv_dir, "rmse_cv.csv"))
ft_m <- leggi_out("farmtreat_mensile.csv")
ft_s <- leggi_out("farmtreat_sintesi.csv")
bw_s <- leggi_out("bai_wang_sintesi.csv")
bn_s <- leggi_out("bai_ng_sintesi.csv")
ols_m <- leggi_out("benchmark_ols_mensile.csv")
rho  <- leggi_out("diagnostica_rho.csv")
ft_m[, mese := as.Date(mese)]
ols_m[, mese := as.Date(mese)]

sink(file.path(out_dir, "controlli_19_tre_numeri.txt"), split = TRUE)
ferma <- function(msg) { sink(); stop(msg, call. = FALSE) }
cat("=== Controlli di 19_tre_numeri.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

# --- 1-3. Errori della CV a h = 1 e soglie ------------------------------------------------------
metodi_test <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre")
soglia_scaletta <- data.table(
  serie  = rep(c("TOTAL", "CP111"), each = 3),
  metodo = rep(metodi_test, 2),
  soglia_scaletta = c(0.47, 0.51, 0.46, 0.65, 0.72, 0.66))

err_h1 <- errori[h == 1 & versione == "std" & metodo %in% metodi_test &
                   (metodo != "FarmTreat" | k == k_ft)]
esclusi <- err_h1[usata == FALSE]
err_h1 <- err_h1[usata == TRUE]

cv <- err_h1[, .(n_errori_cv = .N, rmse_cv_h1 = sqrt(mean(err_liv^2)),
                 max_abs_err = max(abs(err_liv))), by = .(serie, metodo)]
cv <- merge(cv, rmse_cv[h == 1 & versione == "std" & metodo %in% metodi_test &
                          (metodo != "FarmTreat" | k == k_ft), .(serie, metodo, rmse_file = rmse)],
            by = c("serie", "metodo"))
cv <- merge(cv, soglia_scaletta, by = c("serie", "metodo"))
cv[, soglia := z975 * rmse_cv_h1]

cat("1-3. Errori della CV a h = 1 (std), RMSE e soglie\n")
print(cv[, .(serie, metodo, n_errori_cv, rmse_cv_h1, rmse_file, soglia, soglia_scaletta, max_abs_err)],
      row.names = FALSE, digits = 4)
cat("   esclusi dal filtro di gennaio 2017:\n")
print(esclusi[, .(serie, metodo, data_origine, mese_h)], row.names = FALSE)
ok1 <- nrow(cv) == 6 &&
  all(cv[serie == "TOTAL", n_errori_cv] == 61) && all(cv[serie == "CP111", n_errori_cv] == 60) &&
  nrow(esclusi) == 3 && all(esclusi$serie == "CP111") &&
  all(as.Date(esclusi$mese_h) == as.Date("2017-01-01"))
ok2 <- all(abs(cv$rmse_cv_h1 - cv$rmse_file) < 1e-5)
ok3 <- all(abs(cv$soglia - cv$soglia_scaletta) < 0.006)
cat("   1 (61 errori TOTAL, 60 CP111):", ok1, "| 2 (RMSE = rmse_cv.csv):", ok2,
    "| 3 (soglie = scaletta):", ok3, "\n\n")
if (!(ok1 && ok2 && ok3)) ferma("Errori della CV o soglie diversi dall'atteso: nessuna sintesi.")

# --- 6. rho2 per la regola di Bai e Ng ------------------------------------------------------------
rho2 <- rho[ruolo == "regola" & serie == "TOTAL" & versione == "std", rho2]
if (length(rho2) != 1) ferma("rho2 della regola non trovato in diagnostica_rho.csv.")
usa_bn <- rho2 >= 0.71
cat("6. rho2 (TOTAL std, regola):", rho2, "->", if (usa_bn) "Bai e Ng come confronto" else
      "Bai e Ng non si usa (appendice)", "\n\n")

# --- A. Effetti all'impatto, gennaio 2023 -----------------------------------------------------------
eff_imp <- rbind(
  data.table(serie = "TOTAL", metodo = "FarmTreat",
             effetto = ft_m[serie == "TOTAL" & versione == "std" & h == 1, effetto]),
  data.table(serie = "CP111", metodo = "FarmTreat",
             effetto = ft_s[serie == "CP111" & versione == "std" & quantita == "impatto_gen2023", stima]),
  ols_m[mese == gen23, .(serie, metodo = "OLS_benchmark", effetto)],
  bw_s[versione == "std" & quantita == "impatto_gen2023", .(serie, metodo = "BaiWang_pre", effetto = stima)])
if (nrow(eff_imp) != 6 || anyNA(eff_imp$effetto)) ferma("Effetti all'impatto mancanti.")

imp <- merge(eff_imp, cv, by = c("serie", "metodo"))
imp[, t := effetto / rmse_cv_h1]
imp[, p_value := mapply(function(s, m, d) {
  e <- err_h1[serie == s & metodo == m, err_liv]
  (1 + sum(abs(e) >= abs(d))) / (length(e) + 1)
}, serie, metodo, effetto)]

# 4. t e p uguali a quelli gia' salvati (FarmTreat: script 18; Bai e Wang: script 14)
salvati <- rbind(ft_s[versione == "std" & quantita == "impatto_gen2023", .(serie, metodo = "FarmTreat", t, p_value)],
                 bw_s[versione == "std" & quantita == "impatto_gen2023",
                      .(serie, metodo = "BaiWang_pre", t = statistica, p_value)])
c4 <- merge(imp[, .(serie, metodo, t, p_value)], salvati, by = c("serie", "metodo"),
            suffixes = c("", "_salvato"))
cat("4. t e p ricalcolati contro quelli di 18_farmtreat.R e 14_bai_wang.R\n")
print(c4, row.names = FALSE, digits = 6)
ok4 <- nrow(c4) == 4 && all(abs(c4$t - c4$t_salvato) < 1e-5) &&
  all(abs(c4$p_value - c4$p_value_salvato) < 1e-5)
cat("   esito:", ok4, "\n\n")
if (!ok4) ferma("t o p diversi da quelli gia' salvati.")

ruolo_di <- c(FarmTreat = "principale", OLS_benchmark = "robustezza", BaiWang_pre = "robustezza")
imp[, `:=`(esito = "impatto_gen2023", ruolo = ruolo_di[metodo], metodo_p = "empirico sulla CV",
           banda_inf = NA_real_, banda_sup = NA_real_,
           significativo_t = ifelse(abs(t) >= z975, "si", "no"),
           significativo_p = ifelse(p_value < 0.05, "si", "no"),
           nota = paste0(n_errori_cv, " errori della CV a h = 1; p = (1 + #{|e| >= |effetto|}) / ",
                         n_errori_cv + 1))]

# Bai e Ng: solo l'effetto, come confronto, se rho2 >= 0,71 (scelte_cv.md, sezioni 2 e 7.1)
bn_imp <- data.table(serie = "TOTAL", metodo = c("BaiNg_ristima", "BaiNg_tw"),
                     esito = "impatto_gen2023", ruolo = "confronto (descrittivo)")
if (usa_bn) {
  bn_g23 <- bn_s[serie == "TOTAL" & versione == "std" & quantita == "gen2023_osservato_meno_controfattuale"]
  bn_imp[, effetto := bn_g23$stima[match(sub("BaiNg_", "", metodo), bn_g23$metodo)]]
  if (anyNA(bn_imp$effetto)) ferma("Effetto di Bai e Ng a gennaio 2023 mancante in bai_ng_sintesi.csv.")
  bn_imp[, nota := paste0("rho2 = ", format(rho2, nsmall = 4), " >= 0,71; solo effetto, nessun test (15_bai_ng.R)")]
} else {
  bn_imp[, effetto := NA_real_]
  bn_imp[, nota := paste0("rho2 = ", format(rho2, nsmall = 4), " < 0,71: Bai e Ng in appendice")]
}

# --- B, C. Cumulati di FarmTreat (TOTAL), dai blocchi dello script 18 --------------------------------
tot <- ft_m[serie == "TOTAL" & versione == "std"][order(h)]
c5a <- max(abs(cumsum(tot$effetto) - tot$cumulato))
cum <- tot[h %in% c(12, 36), .(serie, metodo = "FarmTreat",
                                esito = ifelse(h == 12, "cumulato_dic2023", "cumulato_dic2025"),
                                ruolo = "principale", effetto = cumulato,
                                banda_inf = cum_banda_inf, banda_sup = cum_banda_sup,
                                p_value = cum_p_blocchi, metodo_p = "blocchi del pre")]
c5 <- merge(cum[, .(esito, effetto, p_value)],
            ft_s[serie == "TOTAL" & versione == "std", .(esito = quantita, stima, p_salvato = p_value)],
            by = "esito")
cat("5. Cumulato di FarmTreat (TOTAL std): max |somma degli effetti - cumulato| =", format(c5a, digits = 2), "\n")
print(c5, row.names = FALSE, digits = 6)
ok5 <- c5a < 1e-4 && nrow(c5) == 2 && all(abs(c5$effetto - c5$stima) < 1e-6) &&
  all(abs(c5$p_value - c5$p_salvato) < 1e-6)
cat("   esito:", ok5, "\n\n")
if (!ok5) ferma("Cumulati di FarmTreat incoerenti con farmtreat_sintesi.csv.")
cum[, `:=`(significativo_p = ifelse(p_value < 0.05, "si", "no"),
           nota = "banda al 95% e p-value dai 181 blocchi di 36 mesi di residui del pre (18_farmtreat.R)")]

# --- D. Effetto medio sui 36 mesi di Bai e Wang e Bai e Ng (solo lettura) ----------------------------
medio <- rbind(
  bw_s[serie == "TOTAL" & versione == "std" & quantita == "effetto_medio_36_mesi",
       .(serie, metodo = "BaiWang_pre", effetto = stima, banda_inf = ic_inf, banda_sup = ic_sup, p_value,
         metodo_p = "HAC (14_bai_wang.R)", nota = "IC al 95%; non si usa per il cumulato")],
  if (usa_bn) bn_s[serie == "TOTAL" & versione == "std" & quantita == "effetto_medio_36_mesi" &
                     metodo %in% c("ristima", "tw"),
                   .(serie, metodo = paste0("BaiNg_", metodo), effetto = stima, banda_inf = ic_inf,
                     banda_sup = ic_sup, p_value, metodo_p = "varianza della sezione 7.2 (15_bai_ng.R)",
                     nota = "IC al 95%; non si usa per il cumulato")])
medio[, `:=`(esito = "effetto_medio_36_mesi",
             ruolo = ifelse(metodo == "BaiNg_tw", "confronto", "effetto medio"),
             significativo_p = ifelse(p_value < 0.05, "si", "no"))]

# --- Tabella di sintesi -------------------------------------------------------------------------------
colonne <- c("serie", "esito", "metodo", "ruolo", "effetto", "rmse_cv_h1", "soglia", "soglia_scaletta",
             "t", "n_errori_cv", "p_value", "metodo_p", "banda_inf", "banda_sup",
             "significativo_t", "significativo_p", "nota")
sintesi <- rbind(imp, bn_imp, cum, medio, fill = TRUE)[, ..colonne]
ord_esito <- c("impatto_gen2023", "cumulato_dic2023", "cumulato_dic2025", "effetto_medio_36_mesi")
ord_met <- c("FarmTreat", "OLS_benchmark", "BaiWang_pre", "BaiNg_ristima", "BaiNg_tw")
sintesi <- sintesi[order(match(serie, c("TOTAL", "CP111")), match(esito, ord_esito), match(metodo, ord_met))]

# --- 7. CP111: percorso di FarmTreat (appendice, descrittivo) ------------------------------------------
# Funzione e dati dallo script 18, eseguendone solo la parte che precede i
# controlli (fino alla definizione di D_di), in un ambiente a parte.
script18 <- parse("R/fase3_stime/18_farmtreat.R", keep.source = FALSE)
is_def <- function(x, nome) is.call(x) && identical(x[[1]], as.name("<-")) &&
  identical(x[[2]], as.name(nome))
fine18 <- which(sapply(script18, is_def, nome = "D_di"))
if (length(fine18) != 1) ferma("Definizione di D_di non trovata in 18_farmtreat.R.")
s18 <- new.env()
for (x in script18[seq_len(fine18)]) eval(x, envir = s18)

ft_cp <- with(s18, farmtreat(Z$std, y_hr$CP111, pre, k_ft[["std"]], TRUE, imp17))
eff_cp <- s18$y_hr$CP111[s18$post] - ft_cp$cf[s18$post]
imp_cp_salvato <- ft_s[serie == "CP111" & versione == "std" & quantita == "impatto_gen2023", stima]
c7 <- abs(eff_cp[1] - imp_cp_salvato)
cat("7. CP111, gennaio 2023 del percorso ricalcolato contro 18_farmtreat.R: differenza", format(c7, digits = 2), "\n")
ok7 <- length(eff_cp) == 36 && s18$date[s18$post[1]] == gen23 && c7 < 1e-6
cat("   esito:", ok7, "\n\n")
if (!ok7) ferma("Percorso di CP111 diverso dall'impatto di 18_farmtreat.R.")

cumulati <- rbind(
  tot[, .(serie, metodo = "FarmTreat", uso = "testo (bande dei blocchi)", mese, h, effetto, cumulato,
          cum_banda_inf, cum_banda_sup, cum_p_blocchi)],
  data.table(serie = "CP111", metodo = "FarmTreat", uso = "appendice, solo descrittivo",
             mese = s18$date[s18$post], h = seq_along(eff_cp), effetto = eff_cp, cumulato = cumsum(eff_cp),
             cum_banda_inf = NA_real_, cum_banda_sup = NA_real_, cum_p_blocchi = NA_real_))

cat("Sintesi dei controlli: 1 =", ok1, "| 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4,
    "| 5 =", ok5, "| 7 =", ok7, "\n")
sink()

# --- Salvataggio ----------------------------------------------------------------------------------------
arrotonda <- function(d) {
  num <- names(d)[sapply(d, is.double)]
  d[, (num) := lapply(.SD, round, 6), .SDcols = num]
}
fwrite(arrotonda(copy(sintesi)),  file.path(out_dir, "tre_numeri_sintesi.csv"))
fwrite(arrotonda(copy(cumulati)), file.path(out_dir, "tre_numeri_cumulati.csv"))
cat("\nScritti tre_numeri_sintesi.csv, tre_numeri_cumulati.csv, controlli_19_tre_numeri.txt in", out_dir, "\n")
