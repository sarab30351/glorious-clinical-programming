# GLORIOUS | From clinical trial data to statistical evidence

[![Live Shiny dashboard](https://img.shields.io/badge/R_Shiny-Live_dashboard-793A62?style=for-the-badge)](https://01a29ee9-320b-f69a-926c-e121440ca27d.share.connect.posit.cloud/)

**An end-to-end statistical programming portfolio built around a published phase III oncology trial.**

Can methylcobalamin reduce capecitabine-induced hand-foot syndrome (HFS) in patients with HER2-negative early breast cancer? I independently re-analysed the publicly released GLORIOUS dataset (234 randomized participants), focusing on traceability, statistical reasoning and reproducible reporting.

## From source data to results

```mermaid
---
config:
  fontFamily: "Avenir Next, Avenir, Arial, sans-serif"
---
flowchart LR
    A["Public trial data"] --> B["CDISC-informed SDTM"]
    B --> C["ADaM"]
    C --> D["SAS<br/>Analysis & TLFs"]
    D --> E["R Shiny"]
    S["SAP & specifications"] -.-> B
    S -.-> D
    B -.-> Q["QC & validation"]
    C -.-> Q
    D -.-> Q

    classDef pipeline fill:#EDE2E9,stroke:#5B3048,color:#3F2535;
    classDef output fill:#5B3048,stroke:#5B3048,color:#FFFFFF;
    classDef oversight fill:#F4F4F4,stroke:#A88B9E,color:#3F2535,stroke-dasharray:4 3;

    class A,B,C pipeline;
    class D,E output;
    class S,Q oversight;
    linkStyle default stroke:#A88B9E,stroke-width:1.5px;
```

- **Study design:** estimand specification, statistical analysis plan and source-data audit.
- **Data engineering:** documented mappings, SDTM-style domains and ADaM derivations.
- **Analysis:** marginal standardization, sensitivity analyses, mixed models, survival analysis and descriptive safety summaries.
- **Reporting:** 12 SAS tables and figures, structural validation and an interactive aggregate-results dashboard.

## Headline result

| Grade ≥2 HFS (ITT) | Placebo | Methylcobalamin |
|---|---:|---:|
| Observed incidence | 34/117 (29.1%) | 17/117 (14.5%) |

**Adjusted risk difference: −14.45 percentage points** (95% CI −24.72 to −4.17).

## Scope & transparency

This is an independent re-analysis. The adjusted CI uses robust analytical variance in place of the planned bootstrap; limitations of the available public data are documented in the dashboard.

**Tools:** R · SAS · CDISC SDTM/ADaM · R Shiny · Git

**Source:** Xia et al. (2025), [GLORIOUS trial dataset, Dryad](https://doi.org/10.5061/dryad.gmsbcc31k) · Trial NCT05165069.

**Author:** Sara Berberi
