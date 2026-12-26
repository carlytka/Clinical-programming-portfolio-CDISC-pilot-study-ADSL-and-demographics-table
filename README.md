# CDISC Pilot Study: ADSL Derivation, Demographics Table and Independent QC in R

A small clinical programming project built on public CDISC pilot study data and the [pharmaverse](https://pharmaverse.org/) R packages. It follows the standard SDTM → ADaM → TLF workflow and validates the work by double programming:

1.  **Analysis dataset.** `R/01_adsl.R` derives the subject-level analysis dataset (ADSL) from SDTM with [{admiral}](https://pharmaverse.github.io/admiral/), following the specification below.
2.  **Table.** `R/02_t_demog.R` produces a summary of demographic and baseline characteristics by treatment arm with [{rtables}](https://insightsengineering.github.io/rtables/) and [{tern}](https://insightsengineering.github.io/tern/).
3.  **Validation.** `R/03_qc_adsl.R` re-derives key ADSL variables independently with plain {dplyr}, without {admiral}, and compares them with the production dataset using [{diffdf}](https://gsk-biostatistics.github.io/diffdf/).

## Data

The data are the SDTM datasets of the CDISC SDTM/ADaM Pilot Project, a study of the xanomeline transdermal therapeutic system in patients with mild to moderate Alzheimer's disease. They come from the [{pharmaversesdtm}](https://pharmaverse.github.io/pharmaversesdtm/) package. The project uses four domains: DM (demographics), EX (exposure), DS (disposition) and VS (vital signs).

## ADSL specification

| Variable | Label | Derivation |
|----|----|----|
| TRT01P / TRT01PN | Planned treatment for period 01 | `DM.ARM`; numeric code = dose in mg (Placebo 0, Low Dose 54, High Dose 81) |
| TRT01A / TRT01AN | Actual treatment for period 01 | `DM.ACTARM`; numeric code as for TRT01PN |
| TRTSDTM / TRTSDT | Datetime / date of first exposure | Earliest `EX.EXSTDTC` among valid doses (EXDOSE \> 0, or EXDOSE = 0 for placebo); missing time imputed as 00:00:00 |
| TRTEDTM / TRTEDT | Datetime / date of last exposure | Latest `EX.EXENDTC` among valid doses; missing time imputed as 23:59:59 |
| TRTDURD | Total treatment duration (days) | TRTEDT − TRTSDT + 1 |
| EOSSTT | End of study status | From the `DS` disposition event: COMPLETED; DISCONTINUED for any other reason; missing for screen failures; ONGOING if no disposition event |
| EOSDT | End of study date | `DS.DSSTDTC` of the disposition event (not for screen failures) |
| DCSREAS | Reason for discontinuation | `DS.DSDECOD` when EOSSTT = DISCONTINUED |
| ITTFL | Intent-to-treat population flag | Y if the subject was randomized (`ARM` is not Screen Failure), else N |
| SAFFL | Safety population flag | Y if the subject received at least one valid dose, else N |
| AGEGR1 / AGEGR1N | Pooled age group 1 | \<65 (1), 65–80 (2), \>80 (3) |
| WEIGHTBL | Baseline weight (kg) | `VS.VSSTRESN` where VSTESTCD = WEIGHT and VSBLFL = Y |

The other variables (identifiers, age, sex, race, ethnicity, country, site) are carried over from DM.

## Outputs

| File | Content |
|----|----|
| `data/adsl.rds`, `data/adsl.xpt` | ADSL as an R dataset and a SAS v5 transport file |
| [`output/t_demog.txt`](output/t_demog.txt), `output/t_demog.html` | Table 14.1.1, Summary of Demographic and Baseline Characteristics (ITT population) |
| [`output/qc_adsl.txt`](output/qc_adsl.txt) | {diffdf} comparison report of production and QC ADSL |

## How to run

In R (4.1 or later), install the packages once:

``` r
install.packages(c(
  "admiral", "pharmaversesdtm", "dplyr", "stringr", "lubridate",
  "haven", "rtables", "tern", "diffdf"
))
```

Then open `cdisc-pilot-adsl.Rproj` in RStudio, so the project folder is the working directory, and run:

``` r
source("run_all.R")
```

The QC script stops with an error if any value differs between the production and QC datasets.

## Repository structure

```         
├── R/
│   ├── 01_adsl.R        # ADSL derivation with {admiral}
│   ├── 02_t_demog.R     # Demographics table with {rtables} and {tern}
│   └── 03_qc_adsl.R     # Independent QC with {dplyr} and {diffdf}
├── data/                # ADSL (generated)
├── output/              # Table and QC report (generated)
└── run_all.R            # Runs the full pipeline
```

The structure of `01_adsl.R` follows the ADSL template that ships with {admiral} (`admiral::use_ad_template("adsl")`).

## Author

Carlos Daniel Jimenez Anaya · Biomedical Engineer, M.Sc. in Biological Sciences · [cd.jimenez\@uniandes.edu.co](mailto:cd.jimenez@uniandes.edu.co){.email}
