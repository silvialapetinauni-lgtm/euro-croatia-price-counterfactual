# Fase 1 — Download dei sottoindici HICP (ECOICOP v2) da Eurostat.
# Salva i dati grezzi in data/raw/ senza alcuna trasformazione.

source("R/00_setup.R")

hicp_raw <- get_eurostat(
  dataset_hicp,
  filters = list(unit = unit_hicp),
  time_format = "date",
  cache = FALSE
)

write_csv(hicp_raw, file.path(path_raw, paste0(dataset_hicp, ".csv")))

# Controlli rapidi per la Fase 1: inizio delle serie croate e numero di voci
# Il nome della colonna della classificazione va verificato al primo download
# (ECOICOP v2: probabilmente "coicop18"); lo cerchiamo per prefisso.
coicop_col <- grep("^coicop", names(hicp_raw), value = TRUE)[1]

hicp_raw |>
  filter(geo == treated_country) |>
  group_by(.data[[coicop_col]]) |>
  summarise(start = min(time), end = max(time), n = n()) |>
  arrange(start) |>
  print(n = Inf)

# TODO: scaricare i pesi HICP per voce (codice del dataset da verificare)
