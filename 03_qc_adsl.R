# -----------------------------------------------------------------------------
# Program : 03_qc_adsl.R
# Purpose : Independent QC (double programming) of key ADSL variables.
#           Re-derives them from SDTM with plain dplyr, without {admiral},
#           and compares them with the production dataset using {diffdf}.
#           Any difference is a QC finding to resolve.
# Input   : pharmaversesdtm::dm, ex, ds; data/adsl.rds
# Output  : output/qc_adsl.txt
# -----------------------------------------------------------------------------

library(dplyr, warn.conflicts = FALSE)
library(lubridate)
library(diffdf)

dm <- pharmaversesdtm::dm
ex <- pharmaversesdtm::ex
ds <- pharmaversesdtm::ds

# Complete dates only: partial dates such as "2014-01" become NA
to_date <- function(dtc) ymd(substr(dtc, 1, 10), quiet = TRUE)

# ---- Treatment dates and duration --------------------------------------------
ex_valid <- ex %>%
  filter(EXDOSE > 0 | (EXDOSE == 0 & grepl("PLACEBO", EXTRT))) %>%
  mutate(start = to_date(EXSTDTC), end = to_date(EXENDTC))

trt_start <- ex_valid %>%
  filter(!is.na(start)) %>%
  group_by(USUBJID) %>%
  summarise(TRTSDT = min(start), .groups = "drop")

trt_end <- ex_valid %>%
  filter(!is.na(end)) %>%
  group_by(USUBJID) %>%
  summarise(TRTEDT = max(end), .groups = "drop")

# ---- End of study status -----------------------------------------------------
eos <- ds %>%
  filter(DSCAT == "DISPOSITION EVENT") %>%
  group_by(USUBJID) %>%
  slice_max(DSSEQ, n = 1) %>%
  ungroup() %>%
  transmute(
    USUBJID,
    EOSSTT = case_when(
      DSDECOD == "COMPLETED"      ~ "COMPLETED",
      DSDECOD == "SCREEN FAILURE" ~ NA_character_,
      TRUE                        ~ "DISCONTINUED"
    )
  )

# ---- QC dataset --------------------------------------------------------------
qc <- dm %>%
  select(USUBJID, AGE, ARM) %>%
  left_join(trt_start, by = "USUBJID") %>%
  left_join(trt_end, by = "USUBJID") %>%
  left_join(eos, by = "USUBJID") %>%
  mutate(
    TRTDURD = as.numeric(TRTEDT - TRTSDT) + 1,
    EOSSTT  = if_else(USUBJID %in% eos$USUBJID, EOSSTT, "ONGOING"),
    AGEGR1  = case_when(AGE < 65 ~ "<65", AGE <= 80 ~ "65-80", AGE > 80 ~ ">80"),
    ITTFL   = if_else(!is.na(ARM) & ARM != "Screen Failure", "Y", "N"),
    SAFFL   = if_else(USUBJID %in% ex_valid$USUBJID, "Y", "N")
  )

# ---- Compare with production -------------------------------------------------
qc_vars <- c("USUBJID", "TRTSDT", "TRTEDT", "TRTDURD", "EOSSTT", "AGEGR1", "ITTFL", "SAFFL")

# Labels are metadata, not values, so drop them before comparing
strip_labels <- function(df) {
  df[] <- lapply(df, function(x) {
    attr(x, "label") <- NULL
    x
  })
  df
}

prod <- readRDS("data/adsl.rds") %>% select(all_of(qc_vars)) %>% strip_labels()
qc   <- qc %>% select(all_of(qc_vars)) %>% strip_labels()

dir.create("output", showWarnings = FALSE)
result <- diffdf(base = prod, compare = qc, keys = "USUBJID", file = "output/qc_adsl.txt")
print(result)

if (diffdf_has_issues(result)) {
  stop("QC found differences between production and QC ADSL. See output/qc_adsl.txt")
}
message("QC passed: production and QC values match for ", length(qc_vars) - 1, " variables.")
