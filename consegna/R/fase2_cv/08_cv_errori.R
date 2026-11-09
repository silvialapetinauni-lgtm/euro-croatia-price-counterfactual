# =====================================================================
# 08_cv_errori.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.4 (prima parte) della scaletta (memorandum v2.14, Sez. 10):
# dagli errori mensili delle previsioni della CV (script 07) all'errore sul
# livello dei prezzi e all'RMSE, origine per origine e in media.
#
#   1. Errore sul livello dopo h mesi = somma dei primi h errori mensili
#      (vero - previsto), dentro ogni origine x serie x metodo x k x versione.
#      Si tengono h = 1, 12, 36.
#   2. CP111 (ristoranti e bar): per ogni h si escludono le origini in cui
#      gennaio 2017 (IVA sulla ristorazione dal 13% al 25%) cade tra i primi h
#      mesi previsti (filtro sulla colonna mese).
#      Restano 60 / 49 / 36 origini a h = 1 / 12 / 36. TOTAL: sempre 61.
#   3. RMSE = radice della media sulle origini dell'errore al quadrato, e RMSE
#      relativo al benchmark OLS (stessa serie, versione e h): sotto 1 il
#      metodo batte il benchmark.
#   4. Figura: errore a h = 12 per origine (TOTAL, std).
#
# Perche' la somma degli errori mensili e' l'errore sul livello: le variazioni
# mensili sono 100 * Delta log P (script 03). Sommando le prime h variazioni
# si ottiene 100 * (log P_{o+h} - log P_o), cioe' di quanto e' salito il
# prezzo (in %, circa) dall'origine. Previsione e realta' partono dallo stesso
# livello P_o, quindi
#   somma(vero - previsto) = 100 * (log P_vero_{o+h} - log P_previsto_{o+h}),
# lo scarto percentuale tra il prezzo vero e quello previsto dopo h mesi. Le
# medie stagionali si cancellano: nel tornare dalla serie destagionalizzata al
# livello si riaggiungono uguali a vero e previsto. Un errore mensile piccolo
# ma sempre dello stesso segno pesa molto sul livello, ed e' quello che conta
# per l'effetto dell'euro sui prezzi.
#
# Input:  output/fase2_cv/previsioni_cv.csv.gz (script 07, formato in R/fase2_cv/README.md;
#         fread legge il .gz se e' installato R.utils)
# Output: output/fase2_cv/errori_cv.csv      (errori origine per origine)
#         output/fase2_cv/rmse_cv.csv        (RMSE e RMSE relativo)
#         output/fase2_cv/figure/errore_h12_per_origine.png
#         output/fase2_cv/controlli_errori_cv.txt (controlli del report)
# Da eseguire dalla cartella principale del progetto. Tempo: pochi secondi.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase2_cv")
fig_dir <- file.path(out_dir, "figure")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

orizzonti <- c(1, 12, 36)
mese_iva  <- as.IDate("2017-01-01")

prev <- fread(file.path(out_dir, "previsioni_cv.csv.gz"))
prev[, `:=`(data_origine = as.IDate(data_origine), mese = as.IDate(mese))]
# Righe attese: 61 origini x 2 serie x 2 versioni x 36 mesi x (OLS, Bai e Wang,
# 2 Bai e Ng, PCR e FarmTreat per k = 1..cv_k_max)
righe_attese <- 61 * 2 * 2 * cv_horizon * (4 + 2 * cv_k_max)
stopifnot(nrow(prev) == righe_attese, !anyNA(prev$previsto), !anyNA(prev$vero))

# --- 1-2. Errore sul livello e filtro di gennaio 2017 ------------------------
chiave <- c("origine", "data_origine", "serie", "metodo", "pannello", "k", "versione")
setorderv(prev, c(chiave, "h"))
prev[, `:=`(err_liv = cumsum(vero - previsto),
            # TRUE da quando gennaio 2017 e' entrato tra i mesi previsti
            iva_2017 = cumsum(mese == mese_iva) > 0),
     by = chiave]

err <- prev[h %in% orizzonti, c(chiave, "h", "mese", "err_liv", "iva_2017"), with = FALSE]
setnames(err, "mese", "mese_h")
# Per TOTAL gennaio 2017 non e' un problema: si tiene sempre
err[, usata := serie == "TOTAL" | !iva_2017]
fwrite(copy(err)[, err_liv := round(err_liv, 6)], file.path(out_dir, "errori_cv.csv"))

# --- 3. RMSE e RMSE relativo al benchmark --------------------------------------
rmse <- err[usata == TRUE, .(n_origini = .N, rmse = sqrt(mean(err_liv^2))),
            by = .(serie, metodo, pannello, k, versione, h)]
bench <- rmse[metodo == "OLS_benchmark", .(serie, versione, h, rmse_bench = rmse)]
rmse <- merge(rmse, bench, by = c("serie", "versione", "h"))
rmse[, rmse_rel := rmse / rmse_bench][, rmse_bench := NULL]
setcolorder(rmse, c("serie", "metodo", "pannello", "k", "versione", "h"))
setorder(rmse, serie, versione, metodo, k, h)
fwrite(copy(rmse)[, `:=`(rmse = round(rmse, 6), rmse_rel = round(rmse_rel, 6))],
       file.path(out_dir, "rmse_cv.csv"))

# --- 4. Figura: errore a h = 12 per origine (TOTAL, std) -----------------------
fig <- err[serie == "TOTAL" & versione == "std" & h == 12 &
           (metodo %in% c("OLS_benchmark", "BaiWang_pre") | (metodo == "PCR" & k == 14))]
metodi_fig <- c(OLS_benchmark = "#7f7f7f", BaiWang_pre = "#c0392b", PCR = "#1f5fa8")
etichette  <- c("OLS benchmark", "Bai-Wang pre (divisions, k = 2)", "PCR (groups, k = 14)")
png(file.path(fig_dir, "errore_h12_per_origine.png"), width = 1600, height = 800, res = 160)
par(mar = c(4, 4, 3, 1))
plot(range(fig$data_origine), range(fig$err_liv), type = "n", xlab = "forecast origin",
     ylab = "error on the price level (pp)",
     main = "TOTAL, standardised: 12-month error by origin (actual - forecast)")
abline(h = 0, col = "grey40")
for (m in names(metodi_fig)) {
  f <- fig[metodo == m][order(data_origine)]
  lines(f$data_origine, f$err_liv, type = "o", pch = 16, cex = 0.6, col = metodi_fig[m], lwd = 1.5)
}
legend("topleft", etichette, col = metodi_fig, lwd = 1.5, pch = 16, bty = "n")
invisible(dev.off())

# --- Controlli -------------------------------------------------------------------
sink(file.path(out_dir, "controlli_errori_cv.txt"), split = TRUE)
cat("=== Controlli di 08_cv_errori.R (", format(Sys.time(), "%Y-%m-%d %H:%M"), ") ===\n\n", sep = "")

cat("1. Origini usate per serie e h (attese: TOTAL 61/61/61, CP111 60/49/36)\n")
n_or <- err[usata == TRUE, .(n = uniqueN(origine)), by = .(serie, h)]
print(dcast(n_or, serie ~ paste0("h", h), value.var = "n"), row.names = FALSE)
ok1 <- identical(n_or[serie == "TOTAL"][order(h), n], c(61L, 61L, 61L)) &&
       identical(n_or[serie == "CP111"][order(h), n], c(60L, 49L, 36L)) &&
       all(rmse[serie == "CP111", n_origini] == c(60, 49, 36)[match(rmse[serie == "CP111", h], orizzonti)])
cat("   esito:", if (ok1) "OK" else "NON SUPERATO", "\n\n")

cat("2. CP111: nessun errore usato contiene gennaio 2017 nei primi h mesi\n")
esclusi <- err[serie == "CP111" & usata == FALSE, .(prima = min(data_origine), ultima = max(data_origine)), by = h]
print(esclusi, row.names = FALSE)
ok2 <- !any(err[usata == TRUE & serie == "CP111", iva_2017]) &&
       all(esclusi$ultima == as.IDate("2016-12-01"))
cat("   esito:", if (ok2) "OK" else "NON SUPERATO", "\n\n")

cat("3. RMSE sul livello, versione std, confronto con il memorandum v2.14\n")
attesi <- rbind(
  data.table(serie = "TOTAL", metodo = "OLS_benchmark", k = NA_integer_, h = orizzonti, atteso = c(0.26, 0.92, 3.93)),
  data.table(serie = "TOTAL", metodo = "BaiWang_pre",   k = 2L,  h = orizzonti, atteso = c(0.23, 1.06, 4.07)),
  data.table(serie = "TOTAL", metodo = "PCR",           k = 14L, h = orizzonti, atteso = c(0.24, 0.41, 0.90)),
  data.table(serie = "CP111", metodo = "OLS_benchmark", k = NA_integer_, h = orizzonti, atteso = c(0.37, 1.19, 2.15)),
  data.table(serie = "CP111", metodo = "BaiWang_pre",   k = 2L,  h = orizzonti, atteso = c(0.34, 1.15, 3.91)),
  data.table(serie = "CP111", metodo = "PCR",           k = 14L, h = orizzonti, atteso = c(0.33, 1.24, 2.71)))
conf <- merge(attesi, rmse[versione == "std", .(serie, metodo, k, h, rmse, rmse_rel)],
              by = c("serie", "metodo", "k", "h"), all.x = TRUE, sort = FALSE)
conf[, ok := !is.na(rmse) & abs(round(rmse, 2) - atteso) < 1e-9]
print(conf[, .(serie, metodo, k, h, rmse = round(rmse, 3), atteso, rmse_rel = round(rmse_rel, 3), ok)],
      row.names = FALSE)
ok3 <- all(conf$ok)
cat("   esito:", if (ok3) "OK (tutti uguali alla seconda cifra decimale)" else "NON SUPERATO", "\n\n")

cat("4. RMSE relativo del benchmark = 1\n")
ok4 <- all(abs(rmse[metodo == "OLS_benchmark", rmse_rel] - 1) < 1e-12)
cat("   esito:", if (ok4) "OK" else "NON SUPERATO", "\n\n")

cat("Sintesi: 1 =", ok1, "| 2 =", ok2, "| 3 =", ok3, "| 4 =", ok4, "\n")
sink()

if (!ok3) stop("Gli RMSE non tornano con il memorandum v2.14: vedi controlli_errori_cv.txt")
stopifnot(ok1, ok2, ok4)
