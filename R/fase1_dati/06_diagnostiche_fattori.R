# =====================================================================
# 06_diagnostiche_fattori.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Diagnostiche sulla struttura fattoriale dei controlli (memorandum v2.12,
# Sez. 8.7; step 1b.4 della scaletta). Solo controlli, quindi nessun problema
# di firewall: si puo' usare anche il post. Due pannelli (divisioni, gruppi)
# e due versioni (standardizzata, non standardizzata).
#
#   1. Forza dei fattori: scree plot; per i primi 5 fattori su quante serie,
#      paesi e voci caricano (R2 di ogni serie sul singolo fattore).
#   2. Correlazione dei residui: |corr| medio tra serie dello stesso paese
#      contro paesi diversi (per i gruppi anche stessa divisione), k = 2, 3, 4.
#   3. Stabilita' dei caricamenti: PCA su 2005-2020 e 2021-2025, correlazione
#      generalizzata di Pelger e Xiong (2022) in [0, k]; riferimento:
#      2005-2012 contro 2013-2020.
#   4. Cambio di regime (Ahn e Luciani, 2024): rapporto tra 1o e 2o autovalore
#      su finestre mobili di 5 e 10 anni, mese per mese.
#
# Input:  data/processed/controlli_*/controlli_*_destag_{std,nostd}.rds
#         (lanciare prima R/fase1_dati/03_trasforma_dati.R)
# Output: output/fase1_dati/diagnostiche_fattori/*.csv e figure/*.png
# Da eseguire dalla cartella principale del progetto. Tempo: circa 1 minuto.
# =====================================================================

library(data.table)

pp      <- "data/processed"
out_dir <- "output/fase1_dati/diagnostiche_fattori"
fig_dir <- file.path(out_dir, "figure")
dir.create(fig_dir, recursive = TRUE, showWarnings = FALSE)

cal  <- readRDS(file.path(pp, "supporto", "calendario.rds"))
anno <- cal$anno
livelli  <- c(divisioni = "divisioni", gruppi = "gruppi")
versioni <- c(std = "standardizzata", nostd = "non standardizzata")

leggi <- function(liv, v) {
  d <- readRDS(file.path(pp, paste0("controlli_", liv), paste0("controlli_", liv, "_destag_", v, ".rds")))
  stopifnot(identical(d$time, cal$time))
  as.matrix(d[, -1])
}
# Prepara un sotto-periodo: centra e, nella versione std, ristandardizza
prepara <- function(X, v) if (v == "std") scale(X) else scale(X, scale = FALSE)

# Correlazione generalizzata (Pelger e Xiong, 2022, Sez. 6): tra 0 e k
gen_corr <- function(L1, L2)
  sum(diag(solve(crossprod(L1), crossprod(L1, L2)) %*% solve(crossprod(L2), crossprod(L2, L1))))

forza <- residui <- stabil <- regime <- autov <- list()

for (liv in livelli) for (v in names(versioni)) {
  X  <- prepara(leggi(liv, v), v)
  TT <- nrow(X); N <- ncol(X)
  ids  <- colnames(X)
  paese <- sub("_.*", "", ids)
  voce  <- sub("^[A-Z]{2}_", "", ids)
  divi  <- substr(voce, 1, 4)                      # CP01, CP02, ...
  sv <- svd(X, nu = 10, nv = 10)
  ev <- sv$d^2
  autov[[paste(liv, v)]] <- data.table(pannello = liv, versione = versioni[[v]], fattore = 1:10,
                                       quota_varianza = ev[1:10] / sum(ev),
                                       rapporto_succ = ev[1:10] / ev[2:11])

  # 1. Forza: R2 di ogni serie sul solo fattore j (fattori ortogonali)
  Fj <- sv$u[, 1:5] * sqrt(TT)
  r2 <- cor(Fj, X)^2
  forza[[paste(liv, v)]] <- rbindlist(lapply(1:5, function(j) {
    r <- r2[j, ]; sel <- r > 0.05
    pc <- tapply(r, paese, sum); pd <- tapply(r, divi, sum)
    data.table(pannello = liv, versione = versioni[[v]], fattore = j,
               quota_varianza = ev[j] / sum(ev),
               serie_R2_sopra_005 = sum(sel), quota_serie = mean(sel),
               paesi_toccati = uniqueN(paese[sel]),
               R2_medio = mean(r),
               paese_top = names(which.max(pc)), quota_paese_top = max(pc) / sum(r),
               divisione_top = names(which.max(pd)), quota_divisione_top = max(pd) / sum(r))
  }))

  # 2. Correlazione dei residui dopo k fattori
  # (nomi diversi dalle colonne della tabella, per non confonderli dentro data.table)
  M_paese <- outer(paese, paese, "==")
  M_div   <- outer(divi, divi, "==")
  residui[[paste(liv, v)]] <- rbindlist(lapply(2:4, function(k) {
    E <- X - sv$u[, 1:k] %*% diag(sv$d[1:k], nrow = k) %*% t(sv$v[, 1:k])
    C <- abs(cor(E)); diag(C) <- NA
    m <- function(sel) mean(C[sel], na.rm = TRUE)
    data.table(pannello = liv, versione = versioni[[v]], k = k,
               stesso_paese = m(M_paese), paesi_diversi = m(!M_paese),
               stesso_paese_stessa_div  = if (liv == "gruppi") m(M_paese & M_div) else NA_real_,
               stesso_paese_div_diversa = if (liv == "gruppi") m(M_paese & !M_div) else NA_real_,
               paesi_diversi_stessa_div = if (liv == "gruppi") m(!M_paese & M_div) else NA_real_)
  }), fill = TRUE)

  # 3. Stabilita' dei caricamenti: PCA separate sui due periodi
  Xr <- leggi(liv, v)
  carichi <- function(righe, k) {
    s <- svd(prepara(Xr[righe, ], v), nu = 0, nv = k)
    s$v[, 1:k, drop = FALSE] %*% diag(s$d[1:k], nrow = k)
  }
  periodi <- list(
    "riferimento: 2005-2012 vs 2013-2020" = list(anno <= 2012, anno >= 2013 & anno <= 2020),
    "2005-2020 vs 2021-2025"              = list(anno <= 2020, anno >= 2021))
  stabil[[paste(liv, v)]] <- rbindlist(lapply(names(periodi), function(p) rbindlist(lapply(1:5, function(k)
    data.table(pannello = liv, versione = versioni[[v]], confronto = p, k = k,
               corr_generalizzata = gen_corr(carichi(periodi[[p]][[1]], k), carichi(periodi[[p]][[2]], k)))))))


  # 4. Cambio di regime: finestre mobili di 60 e 120 mesi che finiscono nel mese t
  regime[[paste(liv, v)]] <- rbindlist(lapply(c(60, 120), function(w) rbindlist(lapply(w:TT, function(t) {
    e <- svd(prepara(Xr[(t - w + 1):t, ], v), nu = 0, nv = 0)$d^2
    data.table(pannello = liv, versione = versioni[[v]], finestra_anni = w / 12,
               fine_finestra = cal$time[t], rapporto_ev1_ev2 = e[1] / e[2],
               quota_ev1 = e[1] / sum(e))
  }))))
}

forza   <- rbindlist(forza);   residui <- rbindlist(residui)
regime  <- rbindlist(regime);  autov   <- rbindlist(autov)
stabil  <- rbindlist(stabil)[, quota_di_k := corr_generalizzata / k]

# Sintesi del cambio di regime: media del rapporto prima e dopo gennaio 2021
regime_sintesi <- regime[, .(media_fino_2020 = mean(rapporto_ev1_ev2[fine_finestra < as.Date("2021-01-01")]),
                             media_dal_2021  = mean(rapporto_ev1_ev2[fine_finestra >= as.Date("2021-01-01")]),
                             massimo = max(rapporto_ev1_ev2),
                             mese_massimo = fine_finestra[which.max(rapporto_ev1_ev2)],
                             valore_dic_2025 = rapporto_ev1_ev2[.N]),
                         by = .(pannello, versione, finestra_anni)]

# --- Figure --------------------------------------------------------------
png(file.path(fig_dir, "scree_due_versioni.png"), width = 1600, height = 650, res = 160)
par(mfrow = c(1, 2), mar = c(4, 4, 3, 1))
for (liv in livelli) {
  a <- autov[pannello == liv]
  plot(1:10, 100 * a[versione == "standardizzata", quota_varianza], type = "b", pch = 16,
       col = "#1f5fa8", ylim = c(0, 100 * max(a$quota_varianza)), xlab = "component",
       ylab = "variance explained (%)", main = if (liv == "gruppi") "Groups" else "Divisions")
  lines(1:10, 100 * a[versione == "non standardizzata", quota_varianza], type = "b", pch = 17, col = "#c0392b")
  legend("topright", c("standardised", "non-standardised"), col = c("#1f5fa8", "#c0392b"),
         pch = c(16, 17), lty = 1, bty = "n")
}
dev.off()

png(file.path(fig_dir, "regime_rapporto_autovalori.png"), width = 1600, height = 1100, res = 160)
par(mfrow = c(2, 2), mar = c(4, 4, 3, 1))
for (liv in livelli) for (v in versioni) {
  r <- regime[pannello == liv & versione == v]
  plot(r[finestra_anni == 5, fine_finestra], r[finestra_anni == 5, rapporto_ev1_ev2], type = "l",
       col = "#1f5fa8", lwd = 1.5, ylim = range(r$rapporto_ev1_ev2), xlab = "end of window",
       ylab = "eigenvalue 1 / eigenvalue 2",
       main = paste(if (liv == "gruppi") "Groups" else "Divisions", "-",
                    if (v == "standardizzata") "standardised" else "non-standardised"))
  lines(r[finestra_anni == 10, fine_finestra], r[finestra_anni == 10, rapporto_ev1_ev2],
        col = "#c0392b", lwd = 1.5)
  abline(v = as.Date("2021-01-01"), lty = 2, col = "grey40")
  legend("topleft", c("5-year window", "10-year window"), col = c("#1f5fa8", "#c0392b"),
         lwd = 1.5, bty = "n")
}
dev.off()

# --- Salvataggio e stampa ----------------------------------------------
fwrite(autov,   file.path(out_dir, "1_autovalori.csv"))
fwrite(forza,   file.path(out_dir, "1_forza_fattori.csv"))
fwrite(residui, file.path(out_dir, "2_correlazione_residui.csv"))
fwrite(stabil,  file.path(out_dir, "3_stabilita_caricamenti.csv"))
fwrite(regime,  file.path(out_dir, "4_regime_finestre_mobili.csv"))
fwrite(regime_sintesi, file.path(out_dir, "4_regime_sintesi.csv"))

options(width = 200)
cat("\n1. Forza dei fattori\n");            print(forza, digits = 3)
cat("\n2. Correlazione dei residui\n");     print(residui, digits = 3)
cat("\n3. Stabilita' dei caricamenti\n");   print(stabil, digits = 3)
cat("\n4. Cambio di regime (sintesi)\n");   print(regime_sintesi, digits = 3)
