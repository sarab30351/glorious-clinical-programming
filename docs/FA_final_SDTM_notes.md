# GLORIOUS | Day 5: Final provisional FA assembly

**Mapping scope:** M42–M56; 15 maximum-toxicity-grade fields. **Input:** `data/sdtm/fa_extension.csv` (the user-selected Day 4 filename), `data/raw/Anonymised_data.xlsx` and `data/sdtm/dm.csv`. **Output:** `data/sdtm/fa.csv`. All paths are relative to the GLORIOUS project root.

## Records and transformation

- Day 4 retained records (M13–M27): **3,327**, unchanged.
- New maximum-grade records (M42–M56): **15 × 234 = 3,510**, including grade zero.
- New records with grade >0: **639**. New grade-zero records: **2,871**.
- Final provisional FA total: **6,837** records across 234 participants.
- One participant has grade **4 lymphopenia**. Do not constrain grading to 0–3.
- Per participant: 15 new records; final **29 or 30 records**, depending on whether a time-to-grade-2/3-HFS observation (M26) was released.

Each new record preserves the source grade (`FAORRES`), repeats it in standardized character form (`FASTRESC`) and numeric form (`FASTRESN`), and uses `FATESTCD=TOXGR`, `FATEST=Toxicity Grade`, `FACAT=TOXICITY ASSESSMENT`, `FASCAT=RELEASED SUMMARY`, `FACOLSRT=MAXIMUM`, and `FAMETHOD=NCI-CTCAE V5.0`. `FAOBJ` is the uppercase source toxicity term. The project-specific `FASPID` contains M42–M56; it is **not** a real source CRF record identifier. No dates, evaluator identities, parent-record links or visits are invented.

| Mapping ID | Source field / `FAOBJ` |
|---|---|
| M42 | Diarrhoea |
| M43 | Nausea |
| M44 | Fatigue |
| M45 | Stomatitis |
| M46 | Vomiting |
| M47 | Leukopenia |
| M48 | Neutropenia |
| M49 | Anaemia |
| M50 | Platelet count decreased |
| M51 | Lymphopenia |
| M52 | AST increased |
| M53 | ALT increased |
| M54 | Bilirubin level increased |
| M55 | ALP increased |
| M56 | Creatinine increased |

## Interpretation and unresolved issues

1. **These are reported maximum toxicity grades, not adverse-event episodes.** Grade zero is preserved as a supplied summary value; it does not establish a recorded AE occurrence. Grades >0 represent **positive subject–term summaries**, not individual event counts.
2. **No AE domain is generated.** The release lacks episode dates, seriousness, causality, outcome and confirmed versioned MedDRA coding; `AEDECOD` is unresolved (mapping query **Q09**). Likewise, laboratory-associated toxicity grades cannot be converted into actual LB measurements.
3. **FA itself remains provisional.** A true Findings About relationship normally refers to an identifiable parent intervention or event. The data lack reliable parent event/exposure records and linking information. Calling `fa.csv` submission-conformant would overstate what the public data support.
4. **No HFS reinterpretation.** Day 3 final and cycle-specific HFS grades remain unchanged, as do Day 4 capecitabine summaries, HFS onset times and treatment compliance.
5. **Future decision:** If the project advances toward regulatory-quality SDTM, reconsider the FA/AE representation with event-level source data and assess linking and controlled terminology under SDTMIG v3.4. Source reconciliation is necessary but not sufficient for conformance.

The QC script independently reconciles **all 3,510 new grades** by source ID, verifies unchanged Day 4 rows, and checks identifiers, map IDs, final per-subject sequence and grade-zero/positive counts. The source profile was inspected independently; **R execution and local QC must still be confirmed in RStudio** because R is unavailable in the creation environment.
