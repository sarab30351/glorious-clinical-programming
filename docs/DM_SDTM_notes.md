# GLORIOUS: Day 1 DM reconstruction notes

## Decision and source

Implement **DM** first using `Anonymised_data.xlsx` and the already prepared `GLORIOUS_CDISC_Mapping_v1.1.xlsx` (M01, M03–M05, M28, M30 and M32). The R script `01_build_dm.R` is designed for a project root with `data/raw/Anonymised_data.xlsx`.

## What is populated

- Stable identifiers: `STUDYID`, `DOMAIN`, `USUBJID`, `SUBJID`.
- Observed site code `SITEID`; age `AGE` and `AGEU`.
- Randomized arm `ARMCD` and `ARM` (not actual exposure).
- `RFSTDTC`: randomization **as a documented project convention**, not observed first-treatment date.
- For the four participants with recorded deaths: `DTHFL=Y`, `DTHDTC=OS_follow_up_time`.

## Explicit limitations

`SEX` and `COUNTRY` are required but not observed in the public data. Protocol eligibility does not justify filling them at participant level. Actual treatment dates, consent date, end of participation, actual arm, race, and reference end date are not available. Missing values are left blank and documented. **This DM is not a conformant submission dataset.**

## Quality gates

The script validates 234 unique subjects, site codes 1–7, treatment codes 0/1, 117 subjects in each treatment arm, four deaths, and no silent imputation of required demographic variables.

The original workbook remains unchanged. The output is a CSV for inspection, not an XPT file or a substitute for Define-XML and a formal SDTM validator.

## Run

```r
source("01_build_dm.R")
```

Requires the `readxl` package. Execute from the project root after putting a copy of the source workbook into `data/raw/`.

## Verification status

Source workbook counts were independently checked during review. The R script itself could not be executed in this environment because R/Rscript is unavailable; run it locally and inspect `data/sdtm/dm.csv` before moving to the next domain.

*Reference start date decision* : RFSTDTC is defined as the participant's randomization date because actual first-dose dates are unavailable in the public dataset. Consequently, study days are relative to randomization. RFXSTDTC remains missing. No treatment dates are imputed.


