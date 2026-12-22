# GLORIOUS | Day 6 | QS implementation and QC notes

## Scope and inputs

- Dataset: `data/sdtm/qs.csv` (provisional, SDTM-aligned).
- Source: `data/raw/Anonymised_data.xlsx`, participant identifiers checked against `data/sdtm/dm.csv`.
- Mapping reference: `GLORIOUS_CDISC_Mapping_v1.1.xlsx`, M33, M36 and M39, plus queries Q14 and Q15.
- SAP reference: `SAP_v1.0(5).Rmd`, section 15 (principal patient-reported outcome) and section 16 (supporting questionnaire outcomes).
- Programs: `programs/sdtm/06_build_qs.R` and `programs/qc/06_validate_qs.R`.
- Does not depend on Day 5's FA file, whose QC sign-off is a separate task.

## Included source fields

| Mapping | Exact source column | VISIT | Expected records |
|---|---|---|---:|
| M33 | `HF_QoL_at_baseline` | `BASELINE` | 234 |
| M36 | `HF_QoL_at_the_end_of_cycle_4_of_capecitabine_treatment` | `END OF CYCLE 4` | 234 |
| M39 | `HF_QoL_at_the_end_of_capecitabine_treatment` | `END OF TREATMENT` | 234 |

Expected 702 records: 690 observed totals and 12 source-coded noncompletions (four participants at each assessment). Baseline is the *nominal assessment label* and is not independently verified against the first dose date.

## Implemented transformations

- Reuse `STUDYID` and `USUBJID` from validated DM. Generate sequential numeric `QSSEQ` (1–3 per participant) in M33, M36, M39 order; retain mapping provenance in `QSSPID`.
- Set `QSTESTCD = HFQOL101` (declared study-local code), `QSTEST = HFQOL1-Daily Activity Total` and `QSCAT = HF-QOL DAILY ACTIVITY`.
- Preserve observed released total in `QSORRES` (character) and without rescaling in `QSSTRESC` (character) and `QSSTRESN` (numeric).
- The source literal `NA` explicitly denotes *questionnaire not completed*, per the supplied README. For these records leave results missing and set `QSSTAT = NOT DONE` and `QSREASND = QUESTIONNAIRE NOT COMPLETED`. Do **not** replace with zero. Genuine blank source cells trigger a check rather than being silently classified as not done.
- Set `QSBLFL = Y` only for an observed nominal baseline total. Leave missing for noncompleted baseline and all later visits.
- Leave `QSDTC`, `VISITNUM`, `QSLOBXFL` and `QSDRVFL` missing. The source does not contain actual questionnaire dates, defined visit numbers, first-exposure dates, or item-level derivation provenance.

## Boundaries and unresolved queries

1. The public release supplies total scores, not the item-level HF-QoL answers or a fully verified scoring algorithm. The protocol's 18 items scored 0–4 suggest a possible 0–72 sum range, **but this is not proof of the released score calculation**. Do not rescore or infer item completion.
2. The six EORTC columns (M34, M35, M37, M38, M40, M41) remain **out of QS** under query Q15. The released totals are not identified as official EORTC scales. In particular, two QLQ-C30 reported totals exceed 100; it would be misleading to label the unspecified totals as a conventional 0–100 scale. They remain in the untouched source for supporting analysis after clarification.
3. `QSBLFL` marks a reported baseline value, not a verified last observation before first dose. Actual assessment dates are not supplied.
5. SAP section 15 plans post-baseline repeated-measures analyses adjusted for baseline HF-QoL and other covariates. The SDTM QS layer preserves source observations; model-ready data and missing-data assumptions belong to a later ADaM/analysis step.

Independent QC checks IDs against DM, one record per participant and timepoint, exact source totals, documented missing-value handling, baseline flags, absence of EORTC records and absence of fabricated dates. All expected counts are source-release-specific assertions; **local R execution is still required**. Archive QC console output for the Day 7 review.
