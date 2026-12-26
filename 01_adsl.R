# -----------------------------------------------------------------------------
# Program : 01_adsl.R
# Purpose : Derive ADSL (Subject-Level Analysis Dataset) from the CDISC pilot
#           study SDTM data, using the pharmaverse {admiral} package.
# Input   : pharmaversesdtm::dm, ex, ds, vs
# Output  : data/adsl.rds, data/adsl.xpt
# Spec    : see the ADSL specification table in README.md
# -----------------------------------------------------------------------------

library(admiral)
library(pharmaversesdtm)
library(dplyr, warn.conflicts = FALSE)
library(stringr)
library(haven)

# ---- Read SDTM ---------------------------------------------------------------
# SAS exports store missing character values as "", so convert them to NA
dm <- convert_blanks_to_na(pharmaversesdtm::dm)
ex <- convert_blanks_to_na(pharmaversesdtm::ex)
ds <- convert_blanks_to_na(pharmaversesdtm::ds)
vs <- convert_blanks_to_na(pharmaversesdtm::vs)

# ---- Treatment variables -----------------------------------------------------
# Numeric codes equal the xanomeline dose in mg (placebo = 0), so outputs sort
# in dose order
trt_n <- c("Placebo" = 0, "Xanomeline Low Dose" = 54, "Xanomeline High Dose" = 81)

adsl <- dm %>%
  select(-DOMAIN) %>%
  mutate(
    TRT01P  = ARM,
    TRT01PN = unname(trt_n[ARM]),
    TRT01A  = ACTARM,
    TRT01AN = unname(trt_n[ACTARM])
  )

# ---- Treatment start, end and duration ---------------------------------------
# A valid dose is any active dose (EXDOSE > 0) or a placebo dose (EXDOSE = 0)
ex_ext <- ex %>%
  derive_vars_dtm(dtc = EXSTDTC, new_vars_prefix = "EXST") %>%
  derive_vars_dtm(dtc = EXENDTC, new_vars_prefix = "EXEN", time_imputation = "last")

adsl <- adsl %>%
  # First valid dose
  derive_vars_merged(
    dataset_add = ex_ext,
    by_vars     = exprs(STUDYID, USUBJID),
    filter_add  = (EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))) &
      !is.na(EXSTDTM),
    new_vars    = exprs(TRTSDTM = EXSTDTM, TRTSTMF = EXSTTMF),
    order       = exprs(EXSTDTM, EXSEQ),
    mode        = "first"
  ) %>%
  # Last valid dose
  derive_vars_merged(
    dataset_add = ex_ext,
    by_vars     = exprs(STUDYID, USUBJID),
    filter_add  = (EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO"))) &
      !is.na(EXENDTM),
    new_vars    = exprs(TRTEDTM = EXENDTM, TRTETMF = EXENTMF),
    order       = exprs(EXENDTM, EXSEQ),
    mode        = "last"
  ) %>%
  derive_vars_dtm_to_dt(source_vars = exprs(TRTSDTM, TRTEDTM)) %>%
  # TRTDURD = TRTEDT - TRTSDT + 1
  derive_var_trtdurd()

# ---- End of study ------------------------------------------------------------
ds_eos <- ds %>%
  filter(DSCAT == "DISPOSITION EVENT") %>%
  derive_vars_dt(dtc = DSSTDTC, new_vars_prefix = "DSST") %>%
  mutate(
    EOSSTT = case_when(
      DSDECOD == "COMPLETED"      ~ "COMPLETED",
      DSDECOD == "SCREEN FAILURE" ~ NA_character_,
      TRUE                        ~ "DISCONTINUED"
    ),
    DCSREAS = if_else(EOSSTT == "DISCONTINUED", DSDECOD, NA_character_),
    EOSDT   = if_else(DSDECOD != "SCREEN FAILURE", DSSTDT, as.Date(NA))
  )

adsl <- adsl %>%
  derive_vars_merged(
    dataset_add    = ds_eos,
    by_vars        = exprs(STUDYID, USUBJID),
    new_vars       = exprs(EOSSTT, EOSDT, DCSREAS),
    order          = exprs(DSSEQ),
    mode           = "last",
    # Subjects with no disposition event are still on study
    missing_values = exprs(EOSSTT = "ONGOING")
  )

# ---- Population flags --------------------------------------------------------
adsl <- adsl %>%
  # ITT: all randomized subjects
  mutate(ITTFL = if_else(!is.na(ARM) & ARM != "Screen Failure", "Y", "N")) %>%
  # Safety: subjects who received at least one valid dose
  derive_var_merged_exist_flag(
    dataset_add   = ex,
    by_vars       = exprs(STUDYID, USUBJID),
    new_var       = SAFFL,
    condition     = EXDOSE > 0 | (EXDOSE == 0 & str_detect(EXTRT, "PLACEBO")),
    false_value   = "N",
    missing_value = "N"
  )

# ---- Demographic groupings ---------------------------------------------------
adsl <- adsl %>%
  mutate(
    AGEGR1 = case_when(
      AGE < 65              ~ "<65",
      AGE >= 65 & AGE <= 80 ~ "65-80",
      AGE > 80              ~ ">80"
    ),
    AGEGR1N = case_when(
      AGEGR1 == "<65"   ~ 1,
      AGEGR1 == "65-80" ~ 2,
      AGEGR1 == ">80"   ~ 3
    )
  )

# ---- Baseline weight ---------------------------------------------------------
adsl <- adsl %>%
  derive_vars_merged(
    dataset_add = vs,
    by_vars     = exprs(STUDYID, USUBJID),
    filter_add  = VSTESTCD == "WEIGHT" & VSBLFL == "Y",
    new_vars    = exprs(WEIGHTBL = VSSTRESN),
    order       = exprs(VSSEQ),
    mode        = "last"
  )

# ---- Keep, order and label variables -----------------------------------------
adsl <- adsl %>%
  select(
    STUDYID, USUBJID, SUBJID, SITEID, COUNTRY,
    AGE, AGEU, AGEGR1, AGEGR1N, SEX, RACE, ETHNIC,
    ARM, ACTARM, TRT01P, TRT01PN, TRT01A, TRT01AN,
    TRTSDTM, TRTSTMF, TRTEDTM, TRTETMF, TRTSDT, TRTEDT, TRTDURD,
    EOSSTT, EOSDT, DCSREAS, ITTFL, SAFFL, WEIGHTBL
  )

labels <- c(
  AGEGR1   = "Pooled Age Group 1",
  AGEGR1N  = "Pooled Age Group 1 (N)",
  TRT01P   = "Planned Treatment for Period 01",
  TRT01PN  = "Planned Treatment for Period 01 (N)",
  TRT01A   = "Actual Treatment for Period 01",
  TRT01AN  = "Actual Treatment for Period 01 (N)",
  TRTSDTM  = "Datetime of First Exposure to Treatment",
  TRTSTMF  = "Time of First Exposure Imput. Flag",
  TRTEDTM  = "Datetime of Last Exposure to Treatment",
  TRTETMF  = "Time of Last Exposure Imput. Flag",
  TRTSDT   = "Date of First Exposure to Treatment",
  TRTEDT   = "Date of Last Exposure to Treatment",
  TRTDURD  = "Total Treatment Duration (Days)",
  EOSSTT   = "End of Study Status",
  EOSDT    = "End of Study Date",
  DCSREAS  = "Reason for Discontinuation from Study",
  ITTFL    = "Intent-To-Treat Population Flag",
  SAFFL    = "Safety Population Flag",
  WEIGHTBL = "Baseline Weight (kg)"
)
for (v in names(labels)) attr(adsl[[v]], "label") <- labels[[v]]
attr(adsl, "label") <- "Subject-Level Analysis Dataset"

# ---- Save --------------------------------------------------------------------
dir.create("data", showWarnings = FALSE)
saveRDS(adsl, "data/adsl.rds")
write_xpt(adsl, "data/adsl.xpt", version = 5, name = "ADSL")

message(
  "ADSL created: ", nrow(adsl), " subjects; ",
  sum(adsl$ITTFL == "Y"), " in ITT; ",
  sum(adsl$SAFFL == "Y"), " in safety population."
)
