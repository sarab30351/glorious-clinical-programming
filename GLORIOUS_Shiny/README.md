# GLORIOUS | Shiny trial results explorer

A read-only portfolio application for the independent re-analysis of the GLORIOUS phase III randomized trial. This dashboard displays the previously generated SAS results without refitting the analyses.

## Run locally

Open RStudio in the extracted `GLORIOUS_Shiny/` directory (the directory containing `app.R`).

```r
install.packages(c("shiny", "ggplot2"))  # Run once if needed
shiny::runApp(".")
```

Alternatively, open `app.R` in RStudio and click **Run App**.

## Contents

| File or directory | Purpose |
|---|---|
| `app.R` | Shiny UI and server |
| `data/` | Aggregate CSVs based on displayed SAS results |
| `www/tlf/` | Original SAS TLF PDFs, renamed by report ID; bytes preserved |
| `www/figures/` | Original figure images used for survival display |
| `www/style.css` | Responsive visual styling |
| `scripts/build_aggregates.py` | Repeatable extraction/transcription from PDF TLFs |
| `tests/check_inputs.R` | R checks for data structure and aggregate consistency |
| `tests/check_aggregates.py` | Equivalent checks runnable without R |
| `PORTFOLIO_README.md` | Candidate copy for a top-level GitHub README; merge with the existing repository README rather than replacing it blindly |

All 12 distinct supplied reports are included (9 tables and 3 figures). Multiple PDF/image renderings of the same report are treated as one report.

## What is interactive?

- Baseline: choose a characteristic.
- Efficacy: choose ITT or reconstructed PP, observed/standardized risk, risk difference/risk ratio, and sensitivity effect measure.
- HFS: choose recorded grade categories for the cycle count display.
- QoL: choose an observed questionnaire.
- Survival: switch DFS/OS; view original SAS curves, risks and milestone estimates.
- Safety: select any recorded grade above 0 versus grade 3+, and select toxicity category.
- TLF archive: filter, open and download the original reports.

## Data provenance

These CSVs are **not direct SAS exports**. Most values were parsed from the original report PDFs using layout-preserving text extraction. Selected primary, sensitivity and joint-test results were explicitly transcribed from the reported values. The displayed rounding is preserved. Observed reconstructed-PP risk percentages are calculated from the reported event counts and denominators; severity stacked-bar percentages use the exact counts divided by 117. Small differences between rounded displayed estimates and rounded contrasts are expected.

The original PDF files are authoritative. The `manifest.csv` maps stable TLF IDs to the originally uploaded filenames. The app never imports individual participant records.

To rebuild CSVs (optional; requires Python 3 and Poppler's `pdftotext`):

```bash
python3 scripts/build_aggregates.py
python3 tests/check_aggregates.py
```

The extraction is tailored to these exact reports; review and update the parser/transcribed values before using a revised SAS report.

## Validation and launch checklist

```bash
Rscript tests/check_inputs.R
```

- Python aggregate checks passed at package creation.
- R syntax was checked for balanced delimiters; **the R/Shiny runtime was unavailable in the build environment**, so actual R execution, UI rendering and interactive smoke tests are still required.
- Run the R checks, launch the app, and exercise each tab and control.
- Verify that original PDFs open and charts match their tables.
- Confirm permission to redistribute any underlying trial material before publishing.
- Deploy only this self-contained app directory, not the parent repository containing participant-level data.

No independent re-estimation of the adjusted models was performed as part of Stage 7.

## Methodological qualifications

The primary estimand is the treatment-policy effect of assignment to methylcobalamin versus placebo on occurrence of grade ≥2 hand-foot syndrome during capecitabine treatment in the ITT population. Marginal standardization adjusts for hormone receptor status and study centre. The primary adjusted 95% CI uses robust analytical variance estimation instead of the percentile bootstrap specified in SAP v1.0; the original table documents this deviation.

The adherence-based PP reconstruction is supportive and cannot verify all protocol criteria. Cycle assessment availability and event-free HFS censoring times are unknown. Cycle counts are not incidence rates; reported onset days are case-only. DFS uses released follow-up dates, survival analyses have few events, and median survival was not reached. EORTC totals have unverified scoring. The protocol-defined safety population and treatment-emergent timing cannot be established. Secondary analyses are supportive or exploratory and nominal p-values are not multiplicity-adjusted.

## Source

GLORIOUS public trial dataset: [Dryad DOI 10.5061/dryad.gmsbcc31k](https://doi.org/10.5061/dryad.gmsbcc31k). SAP v1.0 dated 14 September 2026 is for the independent public-data re-analysis, not prospective prespecification of the original trial.
