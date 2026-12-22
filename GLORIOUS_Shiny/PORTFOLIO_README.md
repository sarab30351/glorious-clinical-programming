# GLORIOUS | Clinical trial statistical programming portfolio

**Independent public-data re-analysis of a randomized phase III oncology trial**

This portfolio demonstrates the end-to-end transformation of released clinical trial data into traceable statistical results: source-data audit, CDISC-informed mapping, SDTM-style domains, ADaM datasets, SAS statistical analysis and an R Shiny results explorer.

## Study question

Does assignment to methylcobalamin, alongside adjuvant capecitabine, reduce grade ≥2 hand-foot syndrome (HFS) in participants with HER2-negative early breast cancer?

The original GLORIOUS trial was multicentre, double-blind and placebo-controlled. The public dataset contains 234 randomized participants (117 per arm). This project is an independent re-analysis of an already published trial, not a new clinical trial or regulatory submission.

## Primary result

| Outcome | Placebo | Methylcobalamin |
|---|---:|---:|
| Grade ≥2 HFS | 34/117 (29.1%) | 17/117 (14.5%) |
| Standardized risk | 29.03% | 14.59% |

- **Adjusted risk difference:** −14.45 percentage points (95% CI −24.72 to −4.17).
- **Adjusted risk ratio:** 0.502 (95% CI 0.300 to 0.840).
- Original-method supporting stratified CMH test: one-sided p = 0.0033.

Estimates compare methylcobalamin with placebo. Adjusted risks come from marginal standardization of a logistic regression adjusting for hormone receptor status and study centre. Robust analytical variance estimation was used rather than the percentile bootstrap planned in SAP v1.0 (SAP deviation). The independent SAP was written after the original trial results were publicly available.

## Workflow

```text
Public anonymized source data
    → source inventory and mapping specification
    → focused SDTM-style datasets
    → ADSL / ADHFS / ADQS / ADTTE
    → SAS tables and figures (FA for recorded toxicity)
    → aggregate result CSVs and original TLF archive
    → R Shiny dashboard
```

## Analysis scope

- Treatment-policy ITT primary estimand; adherence-based reconstructed PP sensitivity analysis.
- Sensitivity scenarios addressing non-HFS treatment modification.
- HFS grade, dose modification and case-only onset summaries.
- HF-QoL repeated-measures mixed model; supporting observed QLQ-C30 and QLQ-BR23 summaries.
- DFS and OS Kaplan–Meier analysis with pointwise 95% CIs.
- Maximum recorded non-HFS toxicity grades by randomized treatment.

## Reproducibility and checks

The analysis uses SDTM/ADaM-style traceability rather than claiming formal submission compliance. The documented ADaM validation and SAS structural QC checks cover participant rosters, inherited treatment assignments, endpoint consistency, data integrity and descriptive summaries. Independent replication of all statistical model results is not claimed. Shiny aggregate checks test consistency of imported results; the app displays the supplied SAS outputs rather than estimating new effects.

## Limitations

- The released dataset does not allow full protocol PP or safety population reconstruction.
- Event-free HFS censoring and cycle-level assessment availability are unknown.
- DFS censoring uses released dates rather than all original protocol rules.
- DFS/OS events are few; secondary outcomes are supportive rather than confirmatory.
- Safety data are maximum recorded grades, not a complete event-level database; treatment-emergent status cannot be established.
- EORTC totals are source-reported with unverified scoring.
- The original trial had already been published before design of this independent re-analysis.

## Dashboard

The `GLORIOUS_Shiny/` directory contains the aggregate-only Shiny application, original SAS TLFs and local run instructions. Run it with `shiny::runApp("GLORIOUS_Shiny")` from the repository root after installing `shiny` and `ggplot2`. The deployment URL should be added after successful testing and publication.

## Source and attribution

Original trial data: [Dryad dataset DOI 10.5061/dryad.gmsbcc31k](https://doi.org/10.5061/dryad.gmsbcc31k). Cite the original trial and data release, and verify source-data licensing and redistribution requirements before public sharing.

Portfolio analysis: Sara Berberi.
