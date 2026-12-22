# GLORIOUS | From clinical trial data to statistical evidence

[![Live Shiny dashboard](https://img.shields.io/badge/R_Shiny-Live_dashboard-793A62?style=for-the-badge)](https://01a29ee9-320b-f69a-926c-e121440ca27d.share.connect.posit.cloud/)

**An end-to-end statistical programming portfolio built around a published phase III oncology trial.**

Can methylcobalamin reduce capecitabine-induced hand-foot syndrome (HFS) in patients with HER2-negative early breast cancer? I independently re-analysed the publicly released GLORIOUS dataset (234 randomized participants), focusing on traceability, statistical reasoning and reproducible reporting.

## From source data to results

`Raw data → CDISC-informed SDTM → ADaM → SAS analysis → R Shiny`

- **Study design:** estimand specification, statistical analysis plan and source-data audit.
- **Data engineering:** documented mappings, SDTM-style domains and ADaM derivations.
- **Analysis:** marginal standardization, sensitivity analyses, mixed models, survival analysis and descriptive safety summaries.
- **Reporting:** 12 SAS tables and figures, structural validation and an interactive aggregate-results dashboard.

## Selected result

| Grade ≥2 HFS (ITT) | Placebo | Methylcobalamin |
|---|---:|---:|
| Observed incidence | 34/117 (29.1%) | 17/117 (14.5%) |

**Adjusted risk difference: −14.45 percentage points** (95% CI −24.72 to −4.17).

## Scope & transparency

This is an independent educational re-analysis, not the original trial or a regulatory submission. The adjusted CI uses robust analytical variance in place of the planned bootstrap; limitations of the available public data are documented in the dashboard. Independent replication of all model estimates is not claimed.

**Tools:** R · SAS · CDISC SDTM/ADaM · R Shiny · Git

**Source:** Xia et al. (2025), [GLORIOUS trial dataset, Dryad](https://doi.org/10.5061/dryad.gmsbcc31k) · Trial NCT05165069.

**Author:** Sara Berberi
