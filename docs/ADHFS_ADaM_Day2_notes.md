# ADHFS, Day 2: primary HFS endpoint

**Scope:** Primary HFS endpoint only. Cycle-level HFS, grade 2 vs grade 3 contrasts, dose modifications and time to HFS are reserved for Days 3–4.

## 1. Analysis purpose and key question

ADSL answers **who is in the analysis**; ADHFS answers **whether each randomized subject developed grade ≥2 HFS**. The GLORIOUS SAP v1.0, §§4.3, 6.1, 9.1 and 10 specifies:

- one binary primary endpoint based on the **final adjudicated HFS grade**;
- `1` for final grade 2 or 3; `0` for grade 0 or 1;
- all randomized subjects retained in ITT, even if their endpoint is missing;
- no automatic conversion of missing grades to 0;
- use randomized treatment assignment (not actual receipt) for analysis.

The resulting dataset is in the ADaM **Basic Data Structure (BDS)**: **one record per participant per parameter**, not one record per adverse-event episode. This is a project-level ADaM reconstruction from public source records, not a regulatory submission claim.

Accepted FA selector:

```
FASPID == "M15"
FATESTCD == "TOXGR"
FAOBJ == "HAND-FOOT SYNDROME"
FASCAT == "RELEASED SUMMARY"
FACOLSRT == "MAXIMUM"
FAACPTFL == "Y"
```

The script checks exactly **one** accepted record per `USUBJID`, then aligns it by `USUBJID` to ADSL. No participant is discarded in a join. It checks that the source `FAORRES` and `FASTRESN` grades agree, with values restricted to 0–3 or missing.

The 234 selected records correspond to the released `Final_HFS_grade` source field. They are **not** the separate dermatologist 1 or 2 grades (`M13`/`M14`) and are **not** the maximum computed from cycles 1–8.

## 3. The two Day 2 parameters

| PARAMCD | Meaning | AVAL | AVALC | Analysis use |
|---|---|---|---|---|
| `HFS2PLUS` | Occurrence of grade ≥2 HFS | `1` = final grade 2/3, `0` = grade 0/1 | `Y`/`N` | **Primary endpoint** |
| `HFSFINAL` | Final adjudicated HFS grade | `0`–`3` | `"0"`–`"3"` | Traceable supporting grade, useful on Day 3 |

For both parameters, `SRCDOM=FA`, `SRCVAR=FASTRESN`, and `SRCSEQ=FASEQ` identify the source SDTM record. `ASEQ` is 1 for the binary parameter and 2 for the final-grade parameter, for each participant. `ANL01FL="Y"` only for a nonmissing primary HFS endpoint among ITT participants.

There is **no valid participant-level HFS assessment date** in the accepted final-grade FA records, so Day 2 does not invent an `ADT`, visit, analysis day, or treatment-emergent flag. The output is not a time-to-event dataset.

## 4. Verified released-data counts

| Group | ITT | Grade 0 | Grade 1 | Grade 2 | Grade 3 | Grade ≥2 |
|---|---:|---:|---:|---:|---:|---:|
| Methylcobalamin | 117 | 57 | 43 | 14 | 3 | 17 |
| Placebo | 117 | 50 | 33 | 29 | 5 | 34 |
| **Total** | **234** | **107** | **76** | **43** | **8** | **51** |

This release has zero missing final grades. Missing-outcome rules remain in the code so a future release does not silently recode missing values to 0. The risk difference **before adjustment** is `(17/117) - (34/117) = -14.5 percentage points` (rounded). The SAP's **primary adjusted** risk difference and its bootstrap confidence interval have **not** been estimated here: they belong to the analysis programming phase.

## 6. Boundaries and limitations

- The accepted FA result is a **released maximum grade summary**, not dated individual assessment events.
- Cycle-specific grades can disagree with final grade. This does not justify overwriting the accepted final result.
- `PPFL` is reconstructed from compliance as agreed on Day 1. PP is only a **supporting** analysis population.
- Missing HFS outcomes would remain missing; `ITTFL` is not conditioned on outcome completeness.
- This build does not estimate treatment effects, fit the SAP's logistic regression, perform marginal standardization, or bootstrap confidence intervals. Those analyses come after the ADaM datasets are complete.
- The public `outcome` column in `Anonymised_data.xlsx` is a useful **independent source-level consistency check** but is deliberately **not** the derivation input, preserving the FA-to-ADHFS chain.