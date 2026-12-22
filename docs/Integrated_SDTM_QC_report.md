# GLORIOUS | Integrated SDTM QC report

**Review date:** 14 November 2026  
**Standard reference:** SDTM v2.0, SDTMIG v3.4, CDISC CT 2026-03-27 (as specified in the project mapping)  
**Mapping:** `GLORIOUS_CDISC_Mapping_v1.1.xlsx`  
**Inputs:** `Anonymised_data.xlsx`; exported `dm.csv`, `sc.csv`, `ss.csv`, `fa.csv`, `qs.csv`; interim `fa_hfs.csv` and `fa_extension.csv`  
**Status:** **Source reconciliation PASS; full SDTM conformance NOT demonstrated.**

## 1. Executive summary

All five focused SDTM-aligned datasets were checked against the original 234-person GLORIOUS source. **34 of 34 independent checks passed**, including participant linkage, domain keys, mapped source values, controlled recodings, source dates, and previous FA output preservation. This result certifies source consistency for the tested fields, **not** complete CDISC conformance or readiness for a regulatory submission.

## 2. Dataset inventory

| Dataset | Rows | Subjects | Contents | Result |
|---|---:|---:|---|---|
| DM | 234 | 234 | Participant identifiers, randomized arm, age, site, randomization reference date, death information | Source checks pass |
| SC | 234 | 234 | Combined hormone receptor status | Source checks pass |
| SS | 234 | 234 | Recorded survival status and OS follow-up date | Source checks pass |
| FA | 6,837 | 234 | HFS grades, maximum toxicity grades, capecitabine modifications, compliance, observed HFS onset durations | Source checks pass |
| QS | 702 | 234 | HF-QoL totals and documented noncompletion at 3 nominal assessments | Source checks pass |
| **Total** | **8,241** | **234** | | |

Records retain the agreed mapping IDs. The 2,574 HFS records from Day 3 and 3,327 FA records from Day 4 are unchanged in the final FA output. The 3,510 added toxicity-grade records and 702 QS records match the source. There are 51 adjudicated final HFS grade ≥2 cases and 12 final-grade-versus-cycle-maximum differences, retained rather than resolved algorithmically.

## 3. What the independent QC verified

- **Structure:** one DM record per subject; unique `(USUBJID, --SEQ)` keys; expected source population in every domain; complete specified map-ID sets.
- **Values:** every mapped SC/SS result, all 6,084 FA grade results, 468 modification summaries, 234 compliance values, 51 observed onset durations, 690 observed HF-QoL values, and 12 noncompletions reconcile to source.
- **Dates:** observed randomization and OS follow-up dates match source; no derived first-treatment or questionnaire dates were introduced.
- **History:** all Day 3 and Day 4 FA records remain identical to the previously exported interim CSVs.
- **Metadata:** the 87 exported variable names match exactly the selected domain-variable rows in `Target variables` within the mapping specification. This is a specification-consistency check, not an external CDISC validation.

The detailed test log is `Day7_independent_audit_results.csv`; the inventories describe every dataset and variable. The independent audit used the original Excel workbook and CSVs. The new **R cross-domain QC program has not been run in this environment**, because R is unavailable; run it locally and retain its report.

## 4. Critical limitations and decisions

| Priority | Issue | Consequence / action |
|---|---|---|
| High | **DM `SEX` and `COUNTRY` are unpopulated.** | These are required demographics under the selected SDTM model. Do not infer participant-level sex or countries from eligibility or site names. Obtain verified data or document the nonconformance. |
| High | **FA parent observations are not reconstructed.** | Most findings-about summaries cannot be linked to corresponding AE, EC, or other parent records; grade zero is not an AE episode. Keep FA explicitly provisional; do not claim full FA conformance. |
| High | **Actual treatment/exposure and assessment dates are missing.** | `RFSTDTC` uses randomization by documented project convention. `RFXSTDTC`, actual arms, FADTC and QSDTC remain blank; no treatment-day claims. |
| High | **Only a focused 5-domain layer is built.** | The SAP's baseline summaries also use menopause status, TNM stage, prior chemotherapy and starting capecitabine dose, which are not in these five outputs. A complete SDTM-to-ADaM traceable path for all SAP analyses requires further domains or a transparently separate source-data staging layer. |
| Medium | **QS total-score definitions and provenance are incomplete.** | HF-QoL item-level answers and scoring verification are unavailable. `HFQOL101` is local terminology; six EORTC totals remain held pending scale identification. Baseline dates are unverified. |
| Medium | **Cycle HFS grades do not establish actual visits.** | Preserve all numeric cycle values without claiming 8 observed visits for every participant. Retain 12 final-versus-cycle-maximum differences. |
| Medium | **SS follow-up may reflect administrative cutoff.** | 215 subjects share OS follow-up date 2024-12-22; its administrative meaning is not documented. Do not infer detailed contact history. |
| Medium | **No submission package / external conformance validation.** | No Define-XML, transport XPT, Trial Design package, or external validator report. Controlled terminology and semantic conformance remain unverified. |

## 5. R code correction made for reproducibility

The Day 5 FA build used character storage for numeric fields in the in-memory R data frame. The replacement `programs/sdtm/05_build_fa_final.R` corrects this without changing any intended values:

- **R, original line 73:** numeric `FASTRESN` is now created with `as.numeric(grade)`.
- **R, new lines 113–124:** after the source-preservation comparison, explicitly cast `FASEQ` to integer, `FASTRESN` to numeric, and `VISITNUM` to numeric; assert successful conversion.

**Why:** these are declared numeric SDTM variables. A numeric-looking CSV cell alone does not prove that its R source column has the required numeric type. Rebuild `fa.csv` using the updated script and rerun Day 5 and Day 7 QC. The source values do not change.

## 6. Project sign-off and next stage

**Pass:** source-level transformation, cross-domain integrity, retained prior FA records, and mapped-field traceability.  
**Open:** unresolved metadata / timing, FA parent-linkage, scope-dependent traceability to all SAP covariates, formal SDTM/CT conformance.  
**Claim suitable for the portfolio:** *Five reproducible SDTM-aligned CSV datasets with independently tested source-to-output reconciliation and a documented conformance-gap register.*
