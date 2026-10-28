# =====================================================================
# 11_lasso_mde.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Fase 2, step 2.6 della scaletta, con i k scelti nello step 2.5 (script 10:
# k = 14 nella versione std, k = 21 nella nostd, per PCR e FarmTreat).
#
#   1. Lasso di FarmTreat (TOTAL e CP111, std e nostd, al k scelto):
#      - in quante origini su 61 seleziona almeno una serie;
#      - quali serie e con quale frequenza, con nome leggibile (paese + gruppo
#        ECOICOP v2 in italiano);
#      - quanto la previsione di FarmTreat si discosta da quella della PCR:
#        in media al mese e sul livello (somma dei primi h mesi) a h = 12 e 36.
#        Si usano tutte le 61 origini anche per CP111: e' una differenza tra
#        due previsioni, non un errore, e gennaio 2017 non la tocca.
#   2. Effetto minimo rilevabile (MDE) = 2,8 x RMSE sul livello (potenza 80%,
#      test bilaterale al 5%: 1,96 + 0,84 = 2,8), per ogni metodo, serie e
#      h = 1, 12, 36 (impatto, dicembre 2023, dicembre 2025). Versione std nel
#      testo, nostd in appendice. Per Bai e Ng due RMSE affiancati, senza
#      scegliere: (a) tutte le origini; (b) solo le origini fino a giugno 2018,
#      dove la PCA tall e quella wide vedono gli stessi fattori.
#      Solo RMSE della CV (dati pre-euro): nessun dato croato dopo il 2022.
#
# Input:  output/fase2_cv/lasso_selezione_cv.csv, previsioni_cv.rds   (script 07)
#         output/fase2_cv/rmse_cv.csv, errori_cv.csv                  (script 08)
#         output/fase2_cv/scelta_k.csv                                (script 10)
# Output: output/fase2_cv/tabelle/lasso_sintesi.csv     (origini con selezione, FarmTreat - PCR)
#         output/fase2_cv/tabelle/lasso_serie.csv       (serie selezionate e frequenza)
#         output/fase2_cv/tabelle/mde.csv               (MDE, tutte le versioni e i campioni)
#         output/fase2_cv/tabelle/mde_std.tex, mde_nostd.tex, lasso_serie_std.tex
# Da eseguire dalla cartella principale del progetto, dopo 07, 08 e 10.
# =====================================================================

library(data.table)
source("R/config.R")

out_dir <- file.path(path_output, "fase2_cv")
tab_dir <- file.path(out_dir, "tabelle")
dir.create(tab_dir, recursive = TRUE, showWarnings = FALSE)

z_mde      <- 2.8                         # 1,96 + 0,84
fine_sotto <- as.IDate("2018-06-01")      # ultima origine del sottocampione di Bai e Ng
n_origini  <- 61

k_cv <- unique(fread(file.path(out_dir, "scelta_k.csv"))[, .(versione, k_scelto)])
stopifnot(nrow(k_cv) == 2, !anyNA(k_cv$k_scelto))
k_di <- setNames(k_cv$k_scelto, k_cv$versione)

# --- Nomi leggibili ---------------------------------------------------------------
# Paesi del donor pool (codici Eurostat) e gruppi ECOICOP v2 (COICOP 2018, base
# 2025 = 100) usati nel pannello dei gruppi, in italiano. Per le voci selezionate
# dal lasso (voci_en) si riporta anche il nome ufficiale inglese, verificato il
# 28 ottobre 2026; il nome diventa "Paese, Official name (italiano)".
paesi <- c(AT = "Austria", BE = "Belgio", CY = "Cipro", CZ = "Cechia", DE = "Germania",
           DK = "Danimarca", EE = "Estonia", EL = "Grecia", ES = "Spagna", FI = "Finlandia",
           FR = "Francia", HU = "Ungheria", IE = "Irlanda", IT = "Italia", LT = "Lituania",
           LU = "Lussemburgo", LV = "Lettonia", MT = "Malta", NL = "Paesi Bassi", PL = "Polonia",
           PT = "Portogallo", RO = "Romania", SE = "Svezia", SI = "Slovenia", SK = "Slovacchia")
stopifnot(setequal(names(paesi), donor_countries))
voci <- c(
  CP011 = "prodotti alimentari", CP012 = "bevande analcoliche",
  CP013 = "servizi di lavorazione di prodotti alimentari",
  CP021 = "bevande alcoliche", CP023 = "tabacco",
  CP031 = "abbigliamento", CP032 = "calzature",
  CP041 = "affitti effettivi dell'abitazione", CP043 = "manutenzione, riparazione e sicurezza dell'abitazione",
  CP044 = "acqua e altri servizi per l'abitazione", CP045 = "energia elettrica, gas e altri combustibili",
  CP051 = "mobili, arredi e tappeti", CP052 = "tessili per la casa", CP053 = "elettrodomestici",
  CP054 = "cristalleria, stoviglie e utensili per la casa", CP055 = "utensili e attrezzature per casa e giardino",
  CP056 = "beni e servizi per la manutenzione ordinaria della casa",
  CP061 = "medicinali e prodotti sanitari", CP062 = "servizi sanitari ambulatoriali",
  CP063 = "servizi ospedalieri", CP064 = "altri servizi sanitari",
  CP071 = "acquisto di mezzi di trasporto", CP072 = "esercizio dei mezzi di trasporto personali",
  CP073 = "servizi di trasporto passeggeri", CP074 = "servizi di trasporto merci",
  CP081 = "apparecchi per l'informazione e la comunicazione", CP082 = "software (esclusi i giochi)",
  CP083 = "servizi di informazione e comunicazione",
  CP091 = "beni durevoli per la ricreazione", CP092 = "altri beni ricreativi",
  CP093 = "prodotti per il giardinaggio e animali domestici", CP094 = "servizi ricreativi e sportivi",
  CP095 = "beni culturali", CP096 = "servizi culturali", CP097 = "giornali, libri e cancelleria",
  CP098 = "pacchetti vacanza",
  CP101 = "istruzione prescolare e primaria", CP102 = "istruzione secondaria",
  CP103 = "istruzione post-secondaria non terziaria", CP104 = "istruzione terziaria",
  CP105 = "istruzione non definita per livello",
  CP111 = "ristoranti, bar, caffè e mense", CP112 = "servizi di alloggio",
  CP121 = "assicurazioni", CP122 = "servizi finanziari",
  CP131 = "cura della persona", CP132 = "altri effetti personali", CP133 = "protezione sociale",
  CP139 = "altri servizi")
voci_pannello <- unique(sub("^[A-Z]{2}_", "",
  fread(file.path(path_processed, "supporto", "elenco_serie.csv"))[pannello == "gruppi", serie]))
stopifnot(all(voci_pannello %in% names(voci)))
voci_en <- c(
  CP023 = "Tobacco", CP055 = "Tools and equipment for house and garden",
  CP071 = "Purchase of vehicles", CP072 = "Operation of personal transport equipment",
  CP073 = "Passenger transport services", CP074 = "Transport services of goods",
  CP096 = "Cultural services", CP097 = "Newspapers, books and stationery",
  CP101 = "Early childhood and primary education", CP111 = "Food and beverage serving services",
  CP133 = "Social protection", CP139 = "Other services")
nome_serie <- function(id) {
  v <- sub("^[A-Z]{2}_", "", id)
  paste0(paesi[sub("_.*", "", id)], ", ",
         fifelse(v %in% names(voci_en), paste0(voci_en[v], " (", voci[v], ")"), voci[v]))
}

# --- 1. Lasso di FarmTreat ----------------------------------------------------------
las <- fread(file.path(out_dir, "lasso_selezione_cv.csv"))
las <- las[k == k_di[versione]]
stopifnot(nrow(las) == n_origini * 2 * 2)

serie_sel <- las[n_selezionate > 0, .(id = unlist(strsplit(serie_selezionate, ";"))),
                 by = .(serie, versione, origine)]
freq <- serie_sel[, .(origini = .N), by = .(serie, versione, id)]
freq[, `:=`(quota_origini = origini / n_origini, nome = nome_serie(id), k = k_di[versione])]
setorder(freq, serie, -versione, -origini, id)
setcolorder(freq, c("serie", "versione", "k", "id", "nome", "origini", "quota_origini"))
fwrite(copy(freq)[, quota_origini := round(quota_origini, 3)], file.path(tab_dir, "lasso_serie.csv"))

# Differenza FarmTreat - PCR (previsioni a precisione piena)
prev <- as.data.table(readRDS(file.path(out_dir, "previsioni_cv.rds")))
prev <- prev[metodo %in% c("PCR", "FarmTreat") & k == k_di[versione]]
dd <- dcast(prev, serie + versione + origine + h ~ metodo, value.var = "previsto")
setorder(dd, serie, versione, origine, h)
dd[, `:=`(d = FarmTreat - PCR), ][, d_liv := cumsum(d), by = .(serie, versione, origine)]
diff_or <- dd[, .(media_abs_mese = mean(abs(d)), liv_h12 = d_liv[h == 12], liv_h36 = d_liv[h == 36]),
              by = .(serie, versione, origine)]
diff_or <- merge(diff_or, las[, .(serie, versione, origine, n_selezionate)],
                 by = c("serie", "versione", "origine"))

sintesi <- diff_or[, .(
  k = k_di[versione[1]],
  origini_con_selezione = sum(n_selezionate > 0),
  quota_origini = mean(n_selezionate > 0),
  serie_per_origine_min = if (any(n_selezionate > 0)) min(n_selezionate[n_selezionate > 0]) else 0L,
  serie_per_origine_max = max(n_selezionate),
  diff_media_abs_mese = mean(media_abs_mese),
  diff_media_abs_mese_se_selezione = if (any(n_selezionate > 0)) mean(media_abs_mese[n_selezionate > 0]) else 0,
  diff_liv_h12_media_abs = mean(abs(liv_h12)), diff_liv_h12_max_abs = max(abs(liv_h12)),
  diff_liv_h36_media_abs = mean(abs(liv_h36)), diff_liv_h36_max_abs = max(abs(liv_h36))),
  by = .(serie, versione)]
setorder(sintesi, serie, -versione)
col_dbl <- names(sintesi)[sapply(sintesi, is.double)]
fwrite(copy(sintesi)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
       file.path(tab_dir, "lasso_sintesi.csv"))

# --- 2. Effetto minimo rilevabile -----------------------------------------------------
metodi <- data.table(
  metodo = c("OLS_benchmark", "FarmTreat", "PCR", "BaiWang_pre", "BaiNg_tw", "BaiNg_ristima"),
  specificazione = c("benchmark OLS", "FarmTreat, gruppi", "PCR, gruppi",
                     "Bai e Wang pre, divisioni, $k = 2$", "Bai e Ng tall-wide, divisioni, $k = 2$",
                     "Bai e Ng con ristima, divisioni, $k = 2$"))
k_ok <- function(metodo, k, versione)
  fifelse(metodo %in% c("PCR", "FarmTreat"), k == k_di[versione],
          fifelse(metodo == "OLS_benchmark", is.na(k), k == k_bai_wang))

rm_tutte <- fread(file.path(out_dir, "rmse_cv.csv"))[metodo %in% metodi$metodo]
rm_tutte <- rm_tutte[k_ok(metodo, k, versione) %in% TRUE, .(serie, metodo, k, versione, h, n_origini, rmse)]
rm_tutte[, campione := "tutte"]
err <- fread(file.path(out_dir, "errori_cv.csv"))[usata == TRUE & metodo %in% metodi$metodo]
err <- err[k_ok(metodo, k, versione) %in% TRUE & as.IDate(data_origine) <= fine_sotto]
rm_sotto <- err[, .(n_origini = .N, rmse = sqrt(mean(err_liv^2))), by = .(serie, metodo, k, versione, h)]
rm_sotto[, campione := "fino_giu2018"]
mde <- rbind(rm_tutte, rm_sotto)
mde[, `:=`(mde = z_mde * rmse, mde_al_mese = z_mde * rmse / h)]
mde[, metodo := factor(metodo, metodi$metodo)]
setorder(mde, versione, serie, campione, metodo, h)
setcolorder(mde, c("versione", "serie", "metodo", "k", "campione", "h", "n_origini", "rmse", "mde", "mde_al_mese"))
col_dbl <- c("rmse", "mde", "mde_al_mese")
fwrite(copy(mde)[, (col_dbl) := lapply(.SD, round, 4), .SDcols = col_dbl],
       file.path(tab_dir, "mde.csv"))

# --- Tabelle LaTeX ----------------------------------------------------------------------
virgola <- function(x, d = 1) formatC(x, format = "f", digits = d, decimal.mark = ",")
riga_mde <- function(v, s, m, camp, etichetta) {
  x <- mde[versione == v & serie == s & metodo == m & campione == camp][order(h)]
  paste0(etichetta, " & ", paste(virgola(x$mde), collapse = " & "), " \\\\")
}
scrivi_mde <- function(v) {
  kk <- k_di[[v]]
  corpo <- unlist(lapply(c("TOTAL", "CP111"), function(s) {
    nome_s <- paste0("\\texttt{", s, "}")
    c(riga_mde(v, s, "OLS_benchmark", "tutte", paste0(nome_s, " & benchmark OLS")),
      riga_mde(v, s, "FarmTreat", "tutte", paste0(" & FarmTreat, gruppi, $k = ", kk, "$")),
      riga_mde(v, s, "PCR", "tutte", paste0(" & PCR, gruppi, $k = ", kk, "$")),
      riga_mde(v, s, "BaiWang_pre", "tutte", " & Bai e Wang pre, divisioni, $k = 2$"),
      riga_mde(v, s, "BaiNg_tw", "tutte", " & Bai e Ng tall-wide (a)"),
      riga_mde(v, s, "BaiNg_tw", "fino_giu2018", " & Bai e Ng tall-wide (b)"),
      riga_mde(v, s, "BaiNg_ristima", "tutte", " & Bai e Ng con ristima (a)"),
      riga_mde(v, s, "BaiNg_ristima", "fino_giu2018", " & Bai e Ng con ristima (b)"),
      "\\midrule")
  }))
  tex <- c("\\begin{table}[H]", "\\centering", "\\small", "\\setlength{\\tabcolsep}{4pt}",
           "\\begin{tabular}{llccc}", "\\toprule",
           "Serie & Specificazione & Impatto ($h=1$) & Dic.~2023 ($h=12$) & Dic.~2025 ($h=36$) \\\\",
           "\\midrule", corpo,
           "\\multicolumn{2}{l}{Riferimento: Eurostat, \\texttt{TOTAL}} & 0,04--0,18 & \\multicolumn{2}{c}{BCE: $\\lesssim 0{,}4$ sull'inflazione annua} \\\\",
           "\\bottomrule", "\\end{tabular}",
           paste0("\\caption{Effetto minimo rilevabile, $2{,}8 \\times$ RMSE della CV (punti percentuali sul ",
                  "livello; potenza 80\\%, test al 5\\%), versione ",
                  if (v == "std") "standardizzata" else "non standardizzata (appendice)",
                  ". $k$ di PCR e FarmTreat scelto dalla CV; Bai e Ng alle divisioni con $k = 2$. \\texttt{CP111} con la stagionalità a due ",
                  "blocchi e senza le finestre che contengono gennaio 2017. Bai e Ng: (a) RMSE su tutte le ",
                  "61 origini; (b) solo sulle origini fino a giugno 2018 (43 per \\texttt{TOTAL}; 42, 31 e 18 ",
                  "per \\texttt{CP111}), dove i fattori del blocco alto e di quello largo coincidono.}"),
           paste0("\\label{tab:mde-", v, "}"), "\\end{table}")
  writeLines(tex, file.path(tab_dir, paste0("mde_", v, ".tex")))
}
for (v in c("std", "nostd")) scrivi_mde(v)

# Serie selezionate dal lasso, versione std
tex_las <- c("\\begin{table}[H]", "\\centering", "\\small", "\\begin{tabular}{l>{\\raggedright\\arraybackslash}p{10cm}r}", "\\toprule",
             "Serie croata & Serie selezionata dal lasso & Origini (su 61) \\\\", "\\midrule")
for (s in c("TOTAL", "CP111")) {
  f <- freq[serie == s & versione == "std"]
  n_sel <- sintesi[serie == s & versione == "std", origini_con_selezione]
  tex_las <- c(tex_las, paste0("\\texttt{", s, "} & almeno una serie & ", n_sel, " \\\\"),
               paste0(" & ", gsub("_", "\\\\_", f$id), ": ", f$nome, " & ", f$origini, " \\\\"), "\\midrule")
}
tex_las[length(tex_las)] <- "\\bottomrule"
tex_las <- c(tex_las, "\\end{tabular}",
             paste0("\\caption{Serie selezionate dal lasso di FarmTreat nella CV, versione standardizzata, $k = ",
                    k_di[["std"]], "$: numero di origini (su 61) in cui ciascuna serie entra nel modello.}"),
             "\\label{tab:lasso-std}", "\\end{table}")
writeLines(tex_las, file.path(tab_dir, "lasso_serie_std.tex"))

# --- Controlli ----------------------------------------------------------------------------
# 1. frequenze coerenti con n_selezionate
ok1 <- all(merge(serie_sel[, .N, by = .(serie, versione, origine)],
                 las[n_selezionate > 0, .(serie, versione, origine, n_selezionate)])[, N == n_selezionate])
# 2. MDE su tutte le origini = 2,8 x RMSE di rmse_cv.csv; origini del sottocampione attese
ok2 <- nrow(mde[campione == "tutte"]) == 2 * 2 * 6 * 3 &&
       identical(sort(unique(mde[campione == "fino_giu2018" & serie == "TOTAL", n_origini])), 43L) &&
       identical(mde[campione == "fino_giu2018" & serie == "CP111" & metodo == "PCR" & versione == "std"][order(h), n_origini],
                 c(42L, 31L, 18L))
# 3. FarmTreat = PCR + lasso: dove il lasso non seleziona nulla le due previsioni coincidono
ok3 <- diff_or[n_selezionate == 0, max(media_abs_mese)] < 1e-10
cat("Controlli 11: 1 (frequenze) =", ok1, "| 2 (MDE, origini) =", ok2,
    "| 3 (FarmTreat = PCR senza selezione) =", ok3, "\n")
stopifnot(ok1, ok2, ok3)
