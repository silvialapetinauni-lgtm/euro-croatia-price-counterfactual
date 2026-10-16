# =====================================================================
# 01_download_hicp.R
# Progetto: l'euro in Croazia e i prezzi al consumo (ML for Economists)
#
# Cosa fa:
#   1. scarica gli indici HICP mensili (Eurostat, ECOICOP v2, base 2025=100)
#      per i paesi UE + Norvegia, Islanda, Svizzera
#   2. scarica i pesi delle voci (per mille, annuali)
#   3. conta quante serie complete ci sono per livello COICOP
#      -> sono i numeri N (controlli), n0 (voci croate) e T0 del memorandum
#
# Output (cartella data/raw/):
#   hicp_minr_I25.rds   indici mensili grezzi
#   hicp_iw.rds         pesi delle voci
#   conteggi.csv        N, n0, T0 per livello COICOP
#
# Prima volta: install.packages(c("hicp", "data.table"))
# Da lanciare dalla cartella principale del repository.
# =====================================================================

library(hicp)
library(data.table)

options(hicp.coicop.version = "ecoicop2.hicp",  # classificazione in uso da febbraio 2026
        hicp.coicop.prefix  = "CP",
        hicp.all.items.code = "TOTAL")

dir.create("data/raw", recursive = TRUE, showWarnings = FALSE)

# --- Paesi -----------------------------------------------------------
# UE27 (attenzione: la Grecia in Eurostat è "EL", non "GR")
ue27  <- c("AT","BE","BG","CY","CZ","DE","DK","EE","EL","ES","FI","FR","HR",
           "HU","IE","IT","LT","LU","LV","MT","NL","PL","PT","RO","SE","SI","SK")
extra <- c("NO","IS","CH")              # solo per la robustezza
paesi <- c(ue27, extra)

# Donor pool principale: UE senza Croazia (trattata) e Bulgaria (euro dal 2026)
donor <- setdiff(ue27, c("HR", "BG"))

# Scarica un paese alla volta: richieste più piccole, e se una fallisce si vede quale.
scarica_per_paese <- function(id, filters, date.range) {
  lista <- lapply(paesi, function(g) {
    message("Scarico ", id, " per ", g, " ...")
    d <- tryCatch(
      hicp::data(id = id, filters = c(filters, list(geo = g)), date.range = date.range),
      error = function(e) { message("  errore: ", conditionMessage(e)); NULL }
    )
    Sys.sleep(1)  # pausa per non sovraccaricare l'API di Eurostat
    d
  })
  vuoti <- paesi[vapply(lista, function(d) is.null(d) || nrow(d) == 0, logical(1))]
  list(dati = rbindlist(lista, fill = TRUE), vuoti = vuoti)
}

# --- 1. Indici mensili -----------------------------------------------
# Se il file esiste già (download fatto in precedenza) lo ricarica e basta.
# Per forzare un nuovo download, cancellare data/raw/hicp_minr_I25.rds.
file_indici <- "data/raw/hicp_minr_I25.rds"

if (file.exists(file_indici)) {
  hicp_raw <- readRDS(file_indici)
  message("Indici già scaricati: caricati dal file (", nrow(hicp_raw), " righe)")
} else {
  res <- scarica_per_paese("prc_hicp_minr", list(unit = "I25"), c("1996-01", "2025-12"))
  # Non salvare un file incompleto: verrebbe poi ricaricato senza accorgersene.
  if (length(res$vuoti) > 0)
    stop("Nessun indice per: ", paste(res$vuoti, collapse = ", "),
         ". Rilanciare lo script (il file non è stato salvato).")
  hicp_raw <- res$dati
  saveRDS(hicp_raw, file_indici)
  message("Indici salvati: ", nrow(hicp_raw), " righe")
}

# --- 2. Pesi delle voci ----------------------------------------------
# La richiesta con tutti i paesi insieme restituiva 404: un paese alla volta,
# dal 2005 (inizio del nostro campione).
file_pesi <- "data/raw/hicp_iw.rds"

if (file.exists(file_pesi)) {
  pesi_raw <- readRDS(file_pesi)
  message("Pesi già scaricati: caricati dal file (", nrow(pesi_raw), " righe)")
} else {
  res <- scarica_per_paese("prc_hicp_iw", list(), c("2005", "2025"))
  if (length(res$vuoti) > 0)
    message("ATTENZIONE: nessun peso per ", paste(res$vuoti, collapse = ", "),
            " (datafilters(id = \"prc_hicp_iw\") mostra i filtri ammessi)")
  pesi_raw <- res$dati
  saveRDS(pesi_raw, file_pesi)
  message("Pesi salvati: ", nrow(pesi_raw), " righe")
}

# --- 3. Conteggi per scegliere il livello COICOP ---------------------
h <- copy(hicp_raw)
h[, values := as.numeric(values)]
if (!inherits(h$time, "Date")) h[, time := as.Date(paste0(time, "-01"))]  # "2005-01" -> data

# Solo l'indice generale e le voci COICOP; fuori gli aggregati speciali (FOOD, NRG, ...)
h <- h[coicop18 == "TOTAL" | grepl("^CP[0-9]+$", coicop18)]
h[, livello := fcase(coicop18 == "TOTAL",  "0_totale",
                     nchar(coicop18) == 4, "1_divisione",     # CP01
                     nchar(coicop18) == 5, "2_gruppo",        # CP011
                     nchar(coicop18) == 6, "3_classe",        # CP0111
                     nchar(coicop18) == 7, "4_sottoclasse",   # CP01111
                     nchar(coicop18) == 8, "5_sottoclasse_nazionale")]  # CP011131

# Una riga per paese-voce-mese: duplicati vorrebbero dire un filtro sbagliato
dup <- h[, .N, by = .(geo, coicop18, time)][N > 1]
if (nrow(dup) > 0) stop("Righe duplicate per paese-voce-mese: controllare i filtri")

# Da quando esistono le serie croate? Se dopo il 2005, spostare 'inizio'.
prima_hr <- h[geo == "HR" & !is.na(values),
              .(prima_osservazione = min(time), ultima = max(time), voci = uniqueN(coicop18)),
              by = livello]
setorder(prima_hr, livello)
print(prima_hr)

inizio    <- as.Date("2005-01-01")
fine_pre  <- as.Date("2022-12-01")  # ultimo mese prima dell'euro
fine_post <- as.Date("2025-12-01")  # Bulgaria nell'euro dal 2026
mesi      <- seq(inizio, fine_post, by = "month")
T0        <- length(seq(inizio, fine_pre, by = "month"))

# Una serie è "completa" se non ha mesi mancanti tra inizio e fine_post
completezza <- h[time >= inizio & time <= fine_post,
                 .(n_ok = sum(!is.na(values))), by = .(geo, coicop18, livello)]
completezza[, completa := n_ok == length(mesi)]
completezza[, quasi    := n_ok >= length(mesi) - 6]  # al massimo 6 mesi mancanti

conteggi <- completezza[, .(
    N_controlli           = sum(completa & geo %in% donor),
    N_controlli_con_extra = sum(completa & geo %in% c(donor, extra)),  # + NO, IS, CH
    n0_voci_croate        = sum(completa & geo == "HR"),
    N_controlli_quasi     = sum(quasi & geo %in% donor)),
  by = livello]
conteggi[, T0 := T0]
conteggi[, N_su_T0 := round(N_controlli / T0, 1)]
setorder(conteggi, livello)
print(conteggi)
fwrite(conteggi, "data/raw/conteggi.csv")

# Paesi con poche serie complete al livello dei gruppi (possibili problemi di copertura)
print(completezza[livello == "2_gruppo", .(gruppi_completi = sum(completa), gruppi = .N),
                  by = geo][order(gruppi_completi)])

# Copertura dei pesi: anni disponibili per paese
if (nrow(pesi_raw) > 0)
  print(pesi_raw[, .(primo_anno = min(time), ultimo_anno = max(time), voci = uniqueN(coicop18)),
                 by = geo][order(primo_anno)])
