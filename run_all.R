# Runs the full pipeline from the project folder:
# 1. derive ADSL, 2. produce the demographics table, 3. independent QC

source("R/01_adsl.R")
source("R/02_t_demog.R")
source("R/03_qc_adsl.R")

