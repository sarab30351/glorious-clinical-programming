# Day 5 | ADQS: Quality-of-life analysis dataset

## Design

ADQS uses the existing ADSL participant population (234) and the three protocol visits: baseline, end of cycle 4, and end of treatment. It creates **three parameters** per participant, with **three records per parameter** (2,106 rows total):

| PARAMCD | Outcome | Source | Interpretation |
|---|---|---|---|
| `HFQOL` | HF-QoL daily activity total | `data/sdtm/qs.csv` | SAP §15 principal patient-reported outcome; local source total |
| `C30TOT` | QLQ-C30 released total | Original `Anonymised_data.xlsx` | Supporting source-reported total; **scoring definition unresolved** |
| `BR23TOT` | QLQ-BR23 released total | Original `Anonymised_data.xlsx` | Supporting source-reported total; **scoring definition unresolved** |

`AVAL` preserves the released numeric score without rescaling. `BASE` repeats the corresponding baseline score. `CHG` is the numerical difference from baseline for post-baseline records, in the **released score units**. `ANL01FL = Y` identifies **nonmissing post-baseline HF-QoL** records with an observed baseline score for the SAP §15 mixed model; EORTC totals are not flagged for that model. `AVISITN` is a local ADaM analysis visit code, **not** an assertion that the unresolved SDTM `VISITNUM` is available.

## Source reconciliation and limitations

- HF-QoL `QSSTRESN` matches the corresponding original Excel values for all **702 participant-visit records**. No disagreement was found in the uploaded source files.
- **Four participants (IDs 119, 197, 204 and 232)** did not complete questionnaires at any of the three visits. Missing values remain missing, giving **36 missing ADQS scores** across all three parameters and visits. Records are retained to make missingness explicit; no imputation occurs.
- Only the HF-QoL source scores currently exist in SDTM `QS`. Mapping query **Q15 remains open**: QLQ-C30 released totals include values **above 100**, and neither EORTC total has a confirmed scoring algorithm or standardized scale identity. The two EORTC parameters in ADQS are **qualified, local analysis parameters**, not validated EORTC global-health or subscale scores, and not new SDTM QS records.
- Individual questionnaire responses, assessment dates, and exact missing-item scoring rules are unavailable. This prevents score reconstruction and verification of assessment timing. The SAP's mixed-model assumptions and model diagnostics are evaluated during **statistical analysis**, not during ADQS derivation.
- `PPFL` is inherited from ADSL and remains an operational reconstructed flag; the HF-QoL primary analysis uses randomized treatment (`TRT01P`), not actual treatment received.