# ADSL analysis notes | GLORIOUS

**Repository:** `glorious-clinical-programming`  
**Suggested location:** `docs/ADSL_analysis_notes.md`  
**Basis:** GLORIOUS SAP v1.0 (§§6–9, 11–12, 19, 22–24), SDTM mapping v1.1, uploaded CSVs, and the latest replacement R scripts.  
**Purpose:** A practical explanation of the ADSL dataset and its use. This note complements the variable specification, derivation-decisions document, and R scripts rather than replacing them.

## 1. What ADSL represents

ADSL is the subject-level ADaM dataset: **one row per randomized participant**, with a unique `USUBJID`. For this public GLORIOUS release, the expected result is **234 rows and 33 columns**, with 117 participants per randomized treatment arm.

ADSL provides participant identifiers, randomized treatment, population flags, and baseline characteristics used repeatedly in analyses. It **does not contain the primary HFS outcome** (ADHFS), questionnaire measurements (ADQS), or analysis times and censoring for DFS/OS (ADTTE).

## 2. SDTM-to-ADSL traceability

The build script reads existing CSV files from `data/sdtm/`, rather than rebuilding SDTM or sourcing the original Excel workbook directly.

| SDTM file | Record selection | Analysis content |
|---|---|---|
| `dm.csv` | One record per subject | IDs, site, age, randomized assignment, reference/randomization date, death fields |
| `sc.csv` | `SCTESTCD == "HRSTAT"` | Hormone receptor status |
| `fa.csv` | `FATESTCD == "TRTCOMP"` and `FAOBJ == "RANDOMIZED STUDY TREATMENT"` | Reported adherence percentage and reconstructed PP status |
| `rp.csv` | `RPTESTCD == "MENOSTAT"` | Menopausal status |
| `rs.csv` | `RSTESTCD == "BCSTAGE"` | Stage I, II, III |
| `cm.csv` | `CMCAT == "PRIOR ANTICANCER THERAPY"` | Previous chemotherapy category |
| `ec.csv` | `ECTRT == "CAPECITABINE"` | Starting total daily capecitabine dose |
| `ss.csv` | `SSTESTCD == "SURVSTAT"` | QC cross-check only for death status |

The build requires exactly one selected record per participant from the seven build inputs. This prevents accidental loss or duplication of subjects when combining domains.

## 3. Three population questions

| Variable | Question | Current decision |
|---|---|---|
| `ITTFL` | Was the participant randomized? | `Y` for all 234 |
| `PPFL` | Does the participant meet the **reconstructed** adherence-based PP definition? | `Y` when treatment compliance is ≥80%, otherwise `N` |
| `SAFFL` | Can receipt of ≥1 randomized dose **and** available safety assessment be established? | Missing, because dose receipt cannot be verified |

The original protocol's PP criteria also require treatment receipt and no clinically significant protocol deviations. These cannot all be verified from the public release. Thus `PPFL` is an **operational reconstruction for a supportive analysis**, not an investigator-verified PP flag. The published PP counts are reproduced, but matching aggregate counts does not prove that every participant's original PP classification is known.

Likewise, a missing `SAFFL` is **not** evidence that the participant did not receive treatment. `TRT01A` and `TRT01AN` remain missing for the same reason. Randomized assignment (`TRT01P`/`TRT01PN`) is not evidence of actual administration.

**Expected counts:** ITT 234 (117 per arm); reconstructed PP 230 (115 per arm); four excluded from reconstructed PP (two per arm).

## 4. The seven SAP baseline characteristics

| SAP §8 characteristic | ADSL variables | Interpretation |
|---|---|---|
| Age | `AGE`, `AGEGR1`, `AGEGR1N` | Age in years; `<60` versus `>=60` |
| Menopausal status | `MENOSTAT`, `MENOSTN` | Premenopausal versus postmenopausal |
| TNM stage | `TNMSTAGE`, `TNMSTGN` | Stage I, II, III; staging edition unspecified |
| Hormone receptor status | `HRSTAT`, `HRSTATN` | Negative versus positive |
| Prior chemotherapy | `CHEMOGRP`, `CHEMOGRN` | None; anthracycline and taxane; taxane |
| Study centre | `SITEID` | Anonymized study centre code |
| Starting capecitabine dose | `CAPDOSE`, `CAPDOSU`, `CAPGR1`, `CAPGR1N` | Reported total **daily** amount; `<=3000` versus `>3000` mg/day |

The `N`-suffixed versions are analysis category codes, **not measured quantities**. `CAPDOSE` is the reported initial dose, not proof that capecitabine was administered. In the original source, the stage is reported as a category; the dataset does **not** establish AJCC edition, staging basis, or exact timing.

The SAP §8 baseline table is **descriptive**; no randomized-arm significance tests for baseline imbalance are planned.

## 5. How ADSL supports the SAP

- **§§6 and 8:** Analysis population denominators, randomized treatment, baseline table and participant disposition information.
- **§9:** Treatment, HR status and study centre for the adjusted primary model. The grade ≥2 HFS response must be derived from ADHFS.
- **§11:** Starting dose and reported study-treatment compliance support review of modification scenarios; modification details belong to other records.
- **§12:** `PPFL` supports the *operational* supportive PP analysis.
- **§§15–19:** ADSL provides subject-level treatment and covariate information for longitudinal, survival and available-data safety outputs, but cannot alone make these analyses complete.

**Software distinction:** SAP §22 specifies SAS for primary statistical analyses and regulatory-style outputs, with R available for independent validation. Deriving ADSL in R does not itself alter that software plan.

## 6. Limitations and open reconciliation

1. **PP status is reconstructed**, because not all treatment-receipt and protocol-deviation conditions can be verified.
2. **Safety population and actual randomized treatment received cannot be established:** `SAFFL`, `TRT01A`, and `TRT01AN` are missing.
3. **Cancer stage is qualified:** I/II/III are supported, but stage system/edition and clinical versus pathological basis are not established.
4. **CM versus mapping discrepancy:** The current `cm.csv` has 17 explicit `CHEMOTHERAPY`/`CMOCCUR=N` records, while the existing mapping workbook v1.1 planned **no CM record** for source `chemo=0`. This should be reconciled in the mapping metadata before claiming full SDTM mapping conformance. ADSL does not infer absence of chemotherapy from a missing CM row.
5. **Dates are limited:** `RANDDT` is based on the study-specific `DM.RFSTDTC` randomization/reference mapping and is **not** an observed first-dose date. A missing `DTHFL` is retained as missing, not recoded to `N`.
6. **Expected counts are study-specific checks**, not universal ADaM rules.