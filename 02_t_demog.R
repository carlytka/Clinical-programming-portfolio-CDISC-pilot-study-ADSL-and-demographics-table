# -----------------------------------------------------------------------------
# Program : 02_t_demog.R
# Purpose : Summary of demographic and baseline characteristics by planned
#           treatment, ITT population, using {rtables} and {tern}.
# Input   : data/adsl.rds
# Output  : output/t_demog.txt, output/t_demog.html
# -----------------------------------------------------------------------------

library(dplyr, warn.conflicts = FALSE)
library(rtables)
library(tern)

adsl <- readRDS("data/adsl.rds")

# ---- Analysis set ------------------------------------------------------------
# Factors fix the display order of columns and categories; df_explicit_na()
# turns remaining character variables into factors and codes NA explicitly
adsl_itt <- adsl %>%
  filter(ITTFL == "Y") %>%
  mutate(
    TRT01P = factor(TRT01P, levels = c("Placebo", "Xanomeline Low Dose", "Xanomeline High Dose")),
    AGEGR1 = factor(AGEGR1, levels = c("<65", "65-80", ">80")),
    SEX    = factor(SEX, levels = c("F", "M"), labels = c("Female", "Male"))
  ) %>%
  df_explicit_na()

# ---- Table layout ------------------------------------------------------------
lyt <- basic_table(
  title          = "Table 14.1.1  Summary of Demographic and Baseline Characteristics",
  subtitles      = "Intent-to-Treat Population",
  main_footer    = "Percentages are based on the number of subjects in each column (N).",
  prov_footer    = "Source: ADSL (CDISC pilot study SDTM, pharmaversesdtm). Program: R/02_t_demog.R",
  show_colcounts = TRUE
) %>%
  split_cols_by("TRT01P") %>%
  add_overall_col("Total") %>%
  analyze_vars(
    vars       = c("AGE", "AGEGR1", "SEX", "RACE", "ETHNIC", "WEIGHTBL"),
    var_labels = c(
      "Age (years)", "Age group (years), n (%)", "Sex, n (%)",
      "Race, n (%)", "Ethnicity, n (%)", "Baseline weight (kg)"
    )
  )

t_demog <- build_table(lyt, df = adsl_itt)
print(t_demog)

# ---- Save --------------------------------------------------------------------
dir.create("output", showWarnings = FALSE)
writeLines(toString(t_demog), "output/t_demog.txt")
htmltools::save_html(as_html(t_demog), file = "output/t_demog.html")

message("Demographics table written to output/t_demog.txt and output/t_demog.html")
