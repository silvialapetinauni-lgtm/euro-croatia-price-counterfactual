# =====================================================================
# 03_diagnostica_bai_wang.R
# Diagnostica preliminare dello stimatore di Bai e Wang con placebo nel tempo.
#
# Usa SOLO dati fino a dicembre 2022: nessuna informazione sul periodo
# dell'euro entra in questi controlli (l'effetto vero resta "al buio").
#
# Per ogni data di trattamento finta D (gen 2013 - gen 2020, 36 mesi di post
# tutti entro il 2022) e per ogni trasformazione (variazioni log a 1, 3, 12 mesi):
#   1. fattori con PCA sui controlli (UE25, gruppi ECOICOP), finestra 2006-01 .. D+35
#      numero di fattori con il criterio IC_p2 di Bai e Ng (kmax = 15)
#   2. per ogni esito croato: regressione sui fattori nel pre (t < D) -> caricamenti lambda(0)
#   3. effetto sul livello dei prezzi dopo 36 mesi:
#        L = somma delle differenze tra serie osservata e controfattuale lambda(0)' f_t
#      (la media degli effetti di Bai e Wang [lambda(1) - lambda(0)]' f_t sul post coincide
#       con la media di queste differenze, perché i residui OLS del post hanno media zero)
#   4. errore standard di L: rumore idiosincratico (varianza di lungo periodo Newey-West)
#      + errore di stima di lambda(0) (matrice HAC)
#
# Poiché a D non è successo nulla, L misura rumore e distorsione:
#   - media e dispersione di L       -> quanto il rumore minaccia le stime
#   - quota di |L| > 1,96 se        -> copertura degli intervalli (dovrebbe essere 5%)
#   - potenza contro un salto vero   -> il più piccolo effetto rilevabile
#
# Output: output/tables/diagnostica_bai_wang.csv, output/tables/diagnostica_bai_wang_gruppi.csv
# Da lanciare dalla cartella principale del repository.
# =====================================================================

library(data.table)
source("R/config.R")

orizzonte <- 36
h_scelte  <- as.numeric(strsplit(Sys.getenv("H_SCELTE", "1,3,12"), ",")[[1]])
# Varianti (da variabili d'ambiente): finestra pre per i caricamenti in mesi (vuoto = tutto il pre)
# e numero di fattori fisso (vuoto = Bai e Ng)
finestra_pre <- as.numeric(Sys.getenv("FINESTRA_PRE", NA))
k_fisso      <- as.numeric(Sys.getenv("K_FISSO", NA))
con_gruppi   <- Sys.getenv("CON_GRUPPI", "1") == "1"
suffisso     <- Sys.getenv("SUFFISSO", "")
date_placebo <- seq(as.Date("2013-01-01"), as.Date("2020-01-01"), by = "month")
inizio_stima <- as.Date("2006-01-01")  # dal 2005 servono 12 mesi per le variazioni annuali

# --- Dati ----------------------------------------------------------------
h <- readRDS(file.path(path_raw, "hicp_minr_I25.rds"))
h <- h[(coicop18 == "TOTAL" | grepl("^CP[0-9]{3}$", coicop18)) & time >= "2005-01" & time <= "2022-12"]
h[, time := as.Date(paste0(time, "-01"))]
mesi <- seq(as.Date("2005-01-01"), last_pre, by = "month")
complete <- h[, .(ok = sum(!is.na(values) & values > 0) == length(mesi)), by = .(geo, coicop18)][ok == TRUE]
h <- h[complete, on = .(geo, coicop18)]
h[, lp := 100 * log(values)]
lp <- dcast(h, time ~ geo + coicop18, value.var = "lp", sep = ":")
tempo <- lp$time
lp <- as.matrix(lp[, -1])

donor_cols <- grep(paste0("^(", paste(donor_countries, collapse = "|"), "):CP"), colnames(lp), value = TRUE)
hr_groups  <- sub("HR:", "", grep("^HR:CP", colnames(lp), value = TRUE))

pesi <- readRDS(file.path(path_raw, "hicp_iw.rds"))[geo == treated_country]
pesi[, anno := as.integer(time)]

# Esiti croati: indice totale e aggregati ponderati dei gruppi
aggregati <- list(
  totale         = "TOTAL",
  arrotondamento = c("CP111", "CP131", "CP096"),        # ristoranti e bar, cura persona, servizi culturali
  alloggi        = "CP112",
  altri_servizi  = c("CP041", "CP043", "CP044", "CP062", "CP063", "CP064", "CP073", "CP074",
                     "CP083", "CP094", "CP098", "CP101", "CP102", "CP104", "CP105",
                     "CP121", "CP122", "CP133", "CP139"),
  beni_no_energia = c("CP011", "CP012", "CP021", "CP023", "CP031", "CP032", "CP051", "CP052",
                      "CP053", "CP054", "CP055", "CP056", "CP061", "CP071", "CP081", "CP091",
                      "CP092", "CP093", "CP095", "CP097", "CP132"),
  energia        = c("CP045", "CP072")                   # energia della casa e carburanti
)

# --- Funzioni ------------------------------------------------------------
variazione <- function(x, k) x - shift(x, k)                     # x è già 100*log
destag <- function(x, mese, idx) x - ave(replace(x, !idx, NA), mese, FUN = function(v) mean(v, na.rm = TRUE))

nw_lrv <- function(e) {                       # varianza di lungo periodo Newey-West
  n <- length(e); e <- e - mean(e); L <- floor(4 * (n / 100)^(2 / 9))
  v <- sum(e^2) / n
  for (l in seq_len(L)) v <- v + 2 * (1 - l / (L + 1)) * sum(e[-(1:l)] * e[1:(n - l)]) / n
  v
}
hac_vcov <- function(X, e, L) {               # matrice HAC dei coefficienti OLS
  n <- nrow(X); u <- X * e; S <- crossprod(u) / n
  for (l in seq_len(L)) { G <- crossprod(u[-(1:l), , drop = FALSE], u[1:(n - l), , drop = FALSE]) / n
                          S <- S + (1 - l / (L + 1)) * (G + t(G)) }
  B <- solve(crossprod(X) / n)
  B %*% S %*% B / n
}
bai_ng <- function(d2, N, Tn, kmax = bai_ng_kmax) {
  ev <- d2 / (N * Tn)
  ic <- sapply(1:kmax, function(k) log(sum(ev[-(1:k)])) + k * (N + Tn) / (N * Tn) * log(min(N, Tn)))
  which.min(ic)
}

# Effetto finto sul livello a 36 mesi e suo errore standard
stima_placebo <- function(y, F, pre, post, k_h) {
  X  <- cbind(1, F)
  b0 <- qr.coef(qr(X[pre, ]), y[pre])
  e  <- y[pre] - X[pre, ] %*% b0
  gap <- y[post] - X[post, ] %*% b0
  sel <- seq(k_h, orizzonte, by = k_h)                 # variazioni non sovrapposte che ricostruiscono il livello
  L  <- sum(gap[sel])
  # rumore: somma di 36/h variazioni non sovrapposte
  e_nov <- rev(rev(e)[seq(1, length(e), by = k_h)])
  v_rum <- length(sel) * nw_lrv(e_nov)
  # stima di lambda(0)
  g <- colSums(X[post, , drop = FALSE][sel, , drop = FALSE])
  V <- hac_vcov(X[pre, ], as.numeric(e), max(k_h, floor(4 * (sum(pre) / 100)^(2 / 9))))
  c(L = L, se = sqrt(v_rum + drop(t(g) %*% V %*% g)))
}

# --- Placebo -------------------------------------------------------------
ris <- list(); ris_g <- list()
for (k_h in h_scelte) {
  message("Variazioni a ", k_h, " mesi ...")
  Y <- apply(lp, 2, variazione, k = k_h)
  for (D in as.list(date_placebo)) {
    fin <- tempo >= inizio_stima & tempo <= seq(D, by = "month", length.out = orizzonte)[orizzonte]
    tt  <- tempo[fin]; mese <- month(tt)
    pre <- tt < D; post <- !pre
    if (!is.na(finestra_pre)) pre <- pre & tt >= seq(D, by = "-1 month", length.out = finestra_pre + 1)[finestra_pre + 1]

    # Fattori dai controlli (non trattati): finestra intera, destagionalizzazione e standardizzazione sulla finestra
    X <- Y[fin, donor_cols]
    if (k_h < 12) X <- apply(X, 2, destag, mese = mese, idx = rep(TRUE, length(tt)))
    X <- scale(X)
    s <- svd(X, nu = bai_ng_kmax, nv = 0)
    k <- if (is.na(k_fisso)) bai_ng(s$d^2, ncol(X), nrow(X)) else k_fisso
    F <- sqrt(nrow(X)) * s$u[, 1:k, drop = FALSE]

    # Esiti croati: medie stagionali calcolate solo sul pre
    Yhr <- Y[fin, paste0("HR:", c("TOTAL", hr_groups)), drop = FALSE]
    colnames(Yhr) <- sub("HR:", "", colnames(Yhr))
    if (k_h < 12) Yhr <- apply(Yhr, 2, destag, mese = mese, idx = pre)
    w <- pesi[anno == year(D)]
    esiti <- sapply(aggregati, function(cc) {
      cc <- intersect(cc, colnames(Yhr))
      if (length(cc) == 1) return(Yhr[, cc])
      p <- w[match(cc, coicop18), values]
      Yhr[, cc, drop = FALSE] %*% (p / sum(p))
    })
    for (nm in colnames(esiti)) {
      r <- stima_placebo(esiti[, nm], F, pre, post, k_h)
      ris[[length(ris) + 1]] <- data.table(h = k_h, D = D, k = k, esito = nm, L = r["L"], se = r["se"])
    }
    if (con_gruppi) for (g in hr_groups) {
      r <- stima_placebo(Yhr[, g], F, pre, post, k_h)
      ris_g[[length(ris_g) + 1]] <- data.table(h = k_h, D = D, gruppo = g, L = r["L"], se = r["se"])
    }
  }
}
ris <- rbindlist(ris); ris_g <- rbindlist(ris_g)

# --- Sintesi ---------------------------------------------------------------
sintesi <- function(d, by) d[, .(
  placebo          = .N,
  fattori_mediana  = if ("k" %in% names(d)) as.numeric(median(k)) else NA_real_,
  distorsione      = round(mean(L), 2),                     # media di L: dovrebbe essere ~0
  dispersione_sd   = round(sd(L), 2),                       # rumore effettivo
  p95_abs_L        = round(quantile(abs(L), 0.95), 2),      # effetto finto superato solo nel 5% dei casi
  se_mediano       = round(median(se), 2),
  rifiuti_5pc      = round(mean(abs(L) > 1.96 * se), 2),     # copertura: dovrebbe essere 0,05
  potenza_1pp      = round(mean(abs(L + 1) > 1.96 * se), 2),
  potenza_2pp      = round(mean(abs(L + 2) > 1.96 * se), 2),
  MDE_80           = round(2.8 * sd(L), 2)                   # effetto rilevabile all'80% (rumore effettivo)
), by = by]

ris[, periodo := fifelse(D <= as.Date("2017-01-01"), "post entro 2019", "post 2020-22")]
tab <- rbind(sintesi(ris, c("h", "esito"))[, periodo := "tutti"],
             sintesi(ris, c("h", "esito", "periodo")))
setorder(tab, esito, periodo, h)
tab_g <- if (nrow(ris_g) == 0) data.table() else sintesi(ris_g, c("h", "gruppo"))[, .(MDE_80_mediana = median(MDE_80),
                                               rifiuti_5pc_mediana = median(rifiuti_5pc)), by = h]

print(tab[periodo == "tutti"], nrows = Inf)
print(tab[periodo != "tutti", .(esito, periodo, h, distorsione, dispersione_sd, rifiuti_5pc, MDE_80)], nrows = Inf)
print(tab_g)

dir.create(path_tables, showWarnings = FALSE, recursive = TRUE)
fwrite(tab, file.path(path_tables, paste0("diagnostica_bai_wang", suffisso, ".csv")))
if (nrow(tab_g) > 0) fwrite(tab_g, file.path(path_tables, paste0("diagnostica_bai_wang_gruppi", suffisso, ".csv")))
