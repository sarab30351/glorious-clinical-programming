# ADTTE Day 4: supportive disease-free and overall survival

## 1. Dataset design

Two ADaM BDS-style parameters per randomized participant, `DFS` and `OS`, yielding 468 records for 234 participants. `STARTDT` is the randomization date from signed-off ADSL, independently checked against the workbook-derived source and DM. `ADT` is the observed released DFS/OS follow-up date. `AVAL` is calendar days `ADT - STARTDT` (no day-one offset), in `DAYS`.

`CNSR=0` for a reported event and `CNSR=1` for censoring. The event flag is reversed from the source status code: source 1=event and 0=no event. No missing date/status records occur in this public release. `ANL01FL=Y` marks an observed time-to-event analysis record, not independent confirmation of the protocol censoring algorithm.

| Parameter | Source date | Source binary status | Event rule |
|---|---|---|---|
| `DFS` | `DFS_follow_up_time` | `Recurrence_or_death_status` | 1 = recurrence or death (composite); otherwise censor at released DFS follow-up |
| `OS` | `OS_follow_up_time` | `Death_status` | 1 = death; otherwise censor at released OS follow-up |

`TRT01P` and `TRT01PN` preserve randomized assignment, not verified actual treatment. Subject attributes are copied from signed-off ADSL without rebuilding ADSL.

## 2. Source traceability and intentional non-SDTM staging

The existing `data/sdtm/rs.csv` has `BCSTAGE` records only; `data/sdtm/ss.csv` has OS survival status and follow-up date. There is currently **no complete final SDTM representation of the DFS follow-up/censoring information**. The file `data/survival_followup.csv` is therefore provided as a clearly identified **raw-source staging extract**, stored directly under the existing `data/` directory, **not** as an SDTM domain. It contains exactly six fields: `USUBJID`, `RANDDT`, `DFSFUDT`, `DFSEVENT`, `OSFUDT`, `OSEVENT`.

Source extraction from `Anonymised_data.xlsx` (`Sheet1`, original ID and five survival fields): `USUBJID = paste0("GLORIOUS-", ID)`; source Excel serial dates are converted using origin **1899-12-30**; event statuses copied as original `0/1`. No imputation, date adjustment, or censoring reconstruction. The original columns are documented in `SRCVAR` / `SRCSTVAR`.

**Independent extraction/source audit:** all 234 staged randomization dates agree with ADSL and DM; OS follow-up dates and event status agree with SS for all 234; the four deaths agree with DM death dates/flags. All eight recorded DFS events precede or coincide with OS follow-up, and all four deaths occur after corresponding DFS events. This does **not** prove the exact protocol DFS event taxonomy or censoring dates.

The mapping workbook's **Q11 remains open**. Even though mapping v1.2 contemplates positive RS recurrence records, the present `rs.csv` does not carry all dates/censoring information required for protocol-defined DFS. Future SDTM implementation should replace the staging CSV input and independently reconcile its output to the signed-off ADTTE.

## 3. Data-specific validation expectations

| Check | Methylcobalamin (n=117) | Placebo (n=117) | Total |
|---|---:|---:|---:|
| DFS events | 3 | 5 | 8 |
| OS deaths | 1 | 3 | 4 |
| DFS censored | 114 | 112 | 226 |
| OS censored | 116 | 114 | 230 |

Independent QC checks 468 records, two parameter codes, unique participant/parameter keys, treatment and population variables against ADSL, dates and elapsed days, event/censor reversal, source provenance, and event counts. It also compares the released OS dates and status to SS, and death timing to DM. These are **dataset-specific regression tests**, not generic ADaM conformity criteria.

## 4. Interpretation and limitations

1. **DFS remains supportive.** The SAP defines disease-free survival from randomization to recurrence or death, but the source lacks detailed last tumour assessments and alternative-anticancer-treatment dates. Consequently, the released DFS follow-up date and indicator are used directly. The resulting analysis is **not an exact protocol-defined DFS reconstruction**.
2. **Composite event identity is limited.** `Recurrence_or_death_status` is a combined flag. The eight released events are consistent with recurrence preceding the four observed deaths, but recurrence subtype, original clinical adjudication and detailed event provenance are unavailable. Do not manufacture these attributes.
3. **OS is based on reported follow-up.** `SS.SSDTC` corroborates the released OS follow-up dates; it does not establish every contact or loss-to-follow-up mechanism in the original trial database.
4. **No HFS time-to-event inference.** The `HFSONSET` parameter in ADHFS is case-only. Its missing noncase censoring times must not be replaced with DFS/OS follow-up dates.
5. **No survival treatment-effect claim at ADaM stage.** Kaplan–Meier estimates, numbers at risk and curves belong to statistical programming. With 8 DFS events and 4 deaths, avoid overinterpreting unstable subgroup or treatment-effect estimates.
6. **Software and mapping qualification.** The SAP §22 describes SAS for principal analyses and R for validation. These R scripts construct and check an ADaM-style dataset, not a submission-qualified SDTM-to-ADaM package or completed SAP statistical output.