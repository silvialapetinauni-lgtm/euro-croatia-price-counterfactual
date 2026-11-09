# =====================================================================
# 05_cv_dummy_standardizzazione.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Cross-validation ufficiale (stesso schema di 04_confronto_livelli.R e della
# v2.8: 61 origini, finestra crescente, errore sul log-livello a h = 1, 12, 36)
# usata per due decisioni aperte della Sezione 5.5 del memorandum:
#
#   A. Dummy delle serie croate
#      CP111: gradino dal 2013 + impulso gennaio 2017 (memorandum) contro
#             alternative senza gradino e con tutto il 2017 fuori dalla stima
#             (trasmissione dell'IVA su piu' mesi);
#      TOTAL: due set di medie (memorandum) contro un set, e impulso a
#             maggio 2012 (aumento delle tariffe di elettricita' e gas).
#   B. Standardizzazione dei controlli prima della PCA: si' (memorandum)
#      contro no (solo media 0), per TOTAL e CP111.
#
# Ai controlli: gruppi (k = 3, Bai e Ng) e divisioni (k = 2). Croazia: solo
# pre, tutto ricalcolato a ogni origine. Una dummy croata entra solo se la sua
# data cade nella finestra di stima; nella previsione l'impulso vale 0 e il
# gradino 1. Le medie stagionali croate escludono i mesi con un impulso.
#
# Input:  data/raw/hicp_minr_I25.rds
# Output: output/fase1_scelte_trasformazioni/stagionalita_standardizzazione/cv_*.csv e cv_sintesi.txt
# Prima volta: install.packages(c("data.table", "glmnet"))
# Da eseguire dalla cartella principale del progetto. Tempo: circa 10 minuti.
# =====================================================================

library(data.table)
library(glmnet)

out_dir <- "output/fase1_scelte_trasformazioni/stagionalita_standardizzazione"
dir.create(out_dir, recursive = TRUE, showWarnings = FALSE)

ue27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
           "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
donor <- setdiff(ue27, c("HR", "BG"))
serie_hr  <- c("TOTAL", "CP111")
dic04     <- as.Date("2004-12-01")
fine_pre  <- as.Date("2022-12-01")
fine_post <- as.Date("2025-12-01")
k_max  <- 15
cv_init <- 120
cv_h   <- 36
H      <- c(1, 12, 36)
k_bn   <- c(gruppo = 3, divisione = 2)    # k di Bai e Ng di ciascun livello (v2.10)

# --- Pannelli (identico a 04_confronto_livelli.R) ----------------------
h <- as.data.table(readRDS("data/raw/hicp_minr_I25.rds"))
h[, values := as.numeric(values)]
h[, time := as.Date(paste0(time, "-01"))]
h <- h[geo %in% c(donor, "HR") & time >= dic04 & time <= fine_post]
h[, livello := fcase(coicop18 == "TOTAL",            "totale",
                     grepl("^CP[0-9]{2}$", coicop18), "divisione",
                     grepl("^CP[0-9]{3}$", coicop18), "gruppo",
                     default = NA_character_)]
h <- h[!is.na(livello)]
h[, id := paste(geo, coicop18, sep = "_")]
mesi_liv <- seq(dic04, fine_post, by = "month")
comp <- h[, .(completa = .N == length(mesi_liv) && all(!is.na(values) & values > 0)),
          by = .(id, geo, coicop18, livello)]
ctrl <- list(
  divisione = comp[completa & geo %in% donor & livello == "divisione", id],
  gruppo    = comp[completa & geo %in% donor & livello == "gruppo",    id])
id_hr <- paste0("HR_", serie_hr)
bench_ids <- lapply(setNames(serie_hr, serie_hr), function(s)
  comp[completa & geo %in% donor & coicop18 == s, id])
tutte <- unique(c(unlist(ctrl), id_hr, unlist(bench_ids)))
w <- dcast(h[id %in% tutte], time ~ id, value.var = "values")
setorder(w, time)
L <- as.matrix(w[, ..tutte])
infl <- 100 * (log(L[-1, , drop = FALSE]) - log(L[-nrow(L), , drop = FALSE]))
date <- w$time[-1]
TT   <- nrow(infl)
T0   <- sum(date <= fine_pre)
mese <- as.integer(format(date, "%m"))
anno <- as.integer(format(date, "%Y"))
stopifnot(TT == 252, T0 == 216, !anyNA(infl))
cat("Controlli: divisioni =", length(ctrl$divisione), "- gruppi =", length(ctrl$gruppo), "\n")

destag <- function(X, use) {
  X <- as.matrix(X)
  for (m in 1:12) {
    sel <- mese == m
    mu  <- colMeans(X[use & sel, , drop = FALSE])
    X[sel, ] <- sweep(X[sel, , drop = FALSE], 2, mu)
  }
  X
}
t_of <- function(d) which(date == as.Date(d))

# --- Specificazioni croate ----------------------------------------------
# due_set: medie stagionali 2005-12 / 2013-22; gradino: dal 2013; impulsi: date
mesi17 <- sprintf("2017-%02d-01", 1:12)
specs <- list(
  TOTAL = list(
    memorandum_due_set      = list(due_set = TRUE,  gradino = FALSE, impulsi = character(0)),
    un_set                  = list(due_set = FALSE, gradino = FALSE, impulsi = character(0)),
    due_set_impulso_mag12   = list(due_set = TRUE,  gradino = FALSE, impulsi = "2012-05-01"),
    due_set_impulso_gen17   = list(due_set = TRUE,  gradino = FALSE, impulsi = "2017-01-01"),
    due_set_solo_forma      = list(due_set = TRUE,  gradino = FALSE, impulsi = character(0),
                                   solo_forma = TRUE)),
  CP111 = list(
    memorandum_gradino_gen17 = list(due_set = FALSE, gradino = TRUE,  impulsi = "2017-01-01"),
    gen17                    = list(due_set = FALSE, gradino = FALSE, impulsi = "2017-01-01"),
    gen_feb_giu17            = list(due_set = FALSE, gradino = FALSE,
                                    impulsi = c("2017-01-01", "2017-02-01", "2017-06-01")),
    tutto_2017               = list(due_set = FALSE, gradino = FALSE, impulsi = mesi17),
    gradino_tutto_2017       = list(due_set = FALSE, gradino = TRUE,  impulsi = mesi17),
    nessuna_dummy            = list(due_set = FALSE, gradino = FALSE, impulsi = character(0))))

hr_prep <- function(s, sp, o) {
  y   <- infl[, paste0("HR_", s)]
  imp <- sapply(sp$impulsi, t_of)
  imp <- imp[imp <= o]
  est <- seq_len(TT) <= o
  fuori <- seq_len(TT) %in% imp
  out <- y
  regimi <- if (sp$due_set) list(anno < 2013, anno >= 2013) else list(rep(TRUE, TT))
  for (reg in regimi) {
    mu <- sapply(1:12, function(m) mean(y[reg & mese == m & est & !fuori]))
    # solo_forma: il break cambia solo la forma della stagionalita' (medie mensili
    # meno la loro media), non il livello; il livello resta quello di tutto il pre
    if (isTRUE(sp$solo_forma)) mu <- mu - mean(mu) + mean(y[est & !fuori])
    for (m in 1:12) out[reg & mese == m] <- y[reg & mese == m] - mu[m]
  }
  D <- matrix(0, TT, 0)
  if (sp$gradino) D <- cbind(D, gradino = as.numeric(anno >= 2013))
  for (i in imp) D <- cbind(D, as.numeric(seq_len(TT) == i))
  list(y = out, D = D, n_imp = length(imp))
}

lasso_bic <- function(Xe, ye, Xf) {
  fit <- glmnet(Xe, ye, lambda.min.ratio = 0.01, nlambda = 100)
  n   <- length(ye)
  rss <- (1 - fit$dev.ratio) * fit$nulldev
  bic <- n * log(rss / n) + fit$df * log(n)
  bic[fit$df > n / 4] <- Inf
  j <- which.min(bic)
  drop(predict(fit, Xf, s = fit$lambda[j]))
}

# --- Cross-validation ----------------------------------------------------
origini <- cv_init:(T0 - cv_h)
righe <- list()
t0 <- Sys.time()
for (l in names(ctrl)) {
  Xraw <- infl[, ctrl[[l]]]
  for (o in origini) {
    e   <- o + cv_h
    use <- seq_len(TT) <= e
    Xd  <- destag(Xraw, use)[1:e, ]
    for (std in c("standardizzati", "non_standardizzati")) {
      Z  <- scale(Xd, center = TRUE, scale = std == "standardizzati")
      sv <- svd(Z, nu = k_max, nv = k_max)
      for (s in serie_hr) for (nm in names(specs[[s]])) {
        sp <- specs[[s]][[nm]]
        if (std == "non_standardizzati" && !grepl("^memorandum", nm)) next
        pr <- hr_prep(s, sp, o)
        y  <- pr$y[1:e]
        D  <- pr$D[1:e, , drop = FALSE]
        Df <- D
        if (ncol(D) > 0) {
          Df[(o + 1):e, ] <- 0
          if (sp$gradino) Df[(o + 1):e, "gradino"] <- D[(o + 1):e, "gradino"]
        }
        # finestre con mesi del 2017 da prevedere (per CP111)
        m17 <- which(anno == 2017)
        salva <- function(metodo, k, pred) {
          err <- cumsum(y[(o + 1):e] - pred)[H]
          righe[[length(righe) + 1]] <<- data.table(
            livello = l, standardizzazione = std, serie = s, spec = nm, metodo = metodo,
            k = k, origine = o, h = H, errore = err,
            gen17_in_previsione = sapply(H, function(hh) any(m17[1] > o & m17[1] <= o + hh)),
            mesi2017_in_previsione = sapply(H, function(hh) any(m17 > o & m17 <= o + hh)))
        }
        for (k in 1:k_max) {
          Fk <- sv$u[, 1:k, drop = FALSE] * sqrt(e)
          X  <- cbind(1, Fk, D)
          Xf <- cbind(1, Fk, Df)
          b  <- lm.fit(X[1:o, , drop = FALSE], y[1:o])$coefficients
          b[is.na(b)] <- 0
          pred <- drop(Xf[(o + 1):e, , drop = FALSE] %*% b)
          salva("PCR", k, pred)
          if (k == k_bn[[l]]) {
            res <- y[1:o] - drop(X[1:o, , drop = FALSE] %*% b)
            Uid <- Z - sv$u[, 1:k, drop = FALSE] %*% diag(sv$d[1:k], nrow = k) %*%
                       t(sv$v[, 1:k, drop = FALSE])
            salva("FarmTreat", k, pred + lasso_bic(Uid[1:o, ], res, Uid[(o + 1):e, ]))
          }
        }
      }
    }
  }
  cat("CV completata:", l, "-", format(Sys.time() - t0), "\n")
}
cv <- rbindlist(righe)
fwrite(cv, file.path(out_dir, "cv_errori.csv"))

riassumi <- function(d) d[, .(rmse = sqrt(mean(errore^2)), distorsione = mean(errore),
                              quota_errori_positivi = mean(errore > 0), n_origini = .N),
                          by = .(livello, standardizzazione, serie, spec, metodo, k, h)]
rmse <- rbind(
  riassumi(cv)[, finestre := "tutte"],
  riassumi(cv[gen17_in_previsione == FALSE])[, finestre := "senza_gen17_in_previsione"],
  riassumi(cv[mesi2017_in_previsione == FALSE])[, finestre := "senza_mesi2017_in_previsione"])
fwrite(rmse, file.path(out_dir, "cv_rmse.csv"))

# --- Sintesi ---------------------------------------------------------------
tab <- function(filtro, titolo) {
  cat("\n", titolo, "\n", sep = "")
  d <- rmse[eval(filtro)]
  d[, cella := sprintf("%.2f (%+.2f)", rmse, distorsione)]
  print(dcast(d, livello + serie + spec + metodo + k ~ paste0("h", h), value.var = "cella"),
        row.names = FALSE)
}
sink(file.path(out_dir, "cv_sintesi.txt"), split = TRUE)
cat("=== CV: RMSE (distorsione media) del log-livello, 61 origini ===\n")
cat("k = k di Bai e Ng (gruppi 3, divisioni 2). Distorsione > 0: il modello sottostima il livello.\n")
for (met in c("PCR", "FarmTreat")) for (fin in c("tutte", "senza_gen17_in_previsione",
                                                  "senza_mesi2017_in_previsione")) {
  d <- rmse[standardizzazione == "standardizzati" & finestre == fin & metodo == met &
            k == k_bn[livello]]
  d[, cella := sprintf("%.2f (%+.2f)", rmse, distorsione)]
  cat("\n--- A. Dummy |", met, "| k di Bai e Ng | finestre:", fin, "---\n")
  print(dcast(d, serie + spec ~ livello + paste0("h", h), value.var = "cella"), row.names = FALSE)
}
cat("\nNumero di origini per finestre (CP111, h = 12): ",
    paste(rmse[serie == "CP111" & h == 12 & spec == "tutto_2017" & metodo == "PCR" & k == 3 &
               livello == "gruppo" & standardizzazione == "standardizzati",
               paste(finestre, n_origini)], collapse = "; "), "\n")

cat("\n--- B. Standardizzazione: specificazione del memorandum, finestre senza gennaio 2017 per CP111 ---\n")
B <- rmse[grepl("^memorandum", spec) & metodo == "PCR" &
          ((serie == "CP111" & finestre == "senza_gen17_in_previsione") |
           (serie == "TOTAL" & finestre == "tutte"))]
cat("\nk di Bai e Ng:\n")
print(dcast(B[k == k_bn[livello]], livello + serie + h ~ standardizzazione,
            value.var = "rmse"), digits = 3)
cat("\nk migliore della CV (media TOTAL e CP111 a h = 12) per ciascun caso:\n")
best <- B[h == 12, .(media = mean(rmse)), by = .(livello, standardizzazione, k)][
  , .SD[which.min(media)], by = .(livello, standardizzazione)]
print(best, digits = 3)
print(merge(B, best[, .(livello, standardizzazione, k)], by = c("livello", "standardizzazione", "k"))[
  , .(livello, standardizzazione, k, serie, h, rmse = round(rmse, 3))])
cat("\nRMSE a h = 12 per k = 1..15 (PCR):\n")
print(dcast(B[h == 12], livello + serie + k ~ standardizzazione, value.var = "rmse"), digits = 3)
cat("\nFarmTreat (k di Bai e Ng):\n")
print(dcast(rmse[grepl("^memorandum", spec) & metodo == "FarmTreat" &
                 ((serie == "CP111" & finestre == "senza_gen17_in_previsione") |
                  (serie == "TOTAL" & finestre == "tutte"))],
            livello + serie + h ~ standardizzazione, value.var = "rmse"), digits = 3)
sink()
