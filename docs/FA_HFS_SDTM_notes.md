# GLORIOUS: Day 3 FA HFS implementation notes

## Scope and outputs

Build the HFS grade component of the dataset using source mapping IDs **M13–M23**. This is the first of three planned FA implementation days.

- Production program: `programs/sdtm/03_build_fa_hfs.R`
- Independent QC: `programs/qc/03_validate_fa_hfs.R`
- Interim output: `data/sdtm/fa_hfs.csv`
- Source: `data/raw/Anonymised_data.xlsx`; subject identifiers linked to `data/sdtm/dm.csv`
- Specifications: `GLORIOUS_CDISC_Mapping_v1.1.xlsx`, Mapping, Target variables, Value rules and Queries sheets; SDTM v2.0 and SDTMIG v3.4.

## Source mapping and cardinality

| Source fields | Mapping IDs | Record rule | Expected records |
|---|---|---|---:|
| `HFS_grade_by_doctor1`, `HFS_grade_by_doctor2` | M13–M14 | One maximum-grade source summary per participant and assessor | 468 |
| `Final_HFS_grade` | M15 | One final endorsed maximum-grade summary per participant | 234 |
| `HFS_grade_at_cycle1` to `HFS_grade_at_cycle8` | M16–M23 | One source-field value per participant and named cycle | 1,872 |
| **Total** | | **11 records per participant (234 participants)** | **2,574** |

`FASEQ` is 1–11 within each participant, assigned in the order M13–M23. `FASPID` preserves the relevant mapping ID for auditing. Later FA fields begin with map ID M24, so sequence numbering will remain deterministic.

## Transformation

- `FATESTCD=TOXGR`, `FATEST=Toxicity Grade`, `FAOBJ=HAND-FOOT SYNDROME`, `FACAT=TOXICITY ASSESSMENT`, `FAMETHOD=NCI-CTCAE V5.0`.
- `FAORRES` retains source 0/1/2/3 as character; `FASTRESC` retains the same grade in character form; `FASTRESN` is the numeric grade. No grade units are assigned.
- `FACOLSRT=MAXIMUM` describes the source fields' reported highest grades.
- M13–M14 have `FAEVAL=INDEPENDENT ASSESSOR` and `FAEVALID=DERMATOLOGIST 1` or `DERMATOLOGIST 2`; M15 has `FAACPTFL=Y`. No adjudicator identity is invented.
- M16–M23 have `FASCAT=CYCLE SUMMARY`, `VISIT=CYCLE 1` through `CYCLE 8`, and matching `VISITNUM`. These are **nominal source cycle labels**, not evidence that the assessments occurred. M13–M15 use `FASCAT=RELEASED SUMMARY`, with visits blank.
- `FADTC` is missing throughout. No actual assessment dates or study days are inferred from the protocol's planned schedule or from randomization (`DM.RFSTDTC`).

## Important findings and limitations

1. **Primary endpoint:** the source `outcome` agrees with `Final_HFS_grade >= 2` for all 234 participants. The final grade identifies 51 grade ≥2 outcomes. Keep the binary endpoint derivation in ADaM; do not add a duplicate FA row solely for the binary outcome.
2. **Assessor disagreement (Q03):** 7 participants have different dermatologist grades. The source does not establish who adjudicated disagreements.
3. **Final versus cycle maximum (Q02):** 12 participants have final grades that differ from their maximum recorded cycle grade (IDs 16, 55, 71, 85, 95, 118, 134, 153, 163, 183, 198 and 209). Preserve both, do not overwrite the final grade.
4. **Cycle availability (Q01):** every participant has eight numeric cycle fields despite the decreasing denominators in the published Table S5. Forty-nine participants have a subsequent zero after an earlier grade ≥2. Source `0` values remain `0`; no records are declared NOT DONE, and the 1,872 values must **not** be reported as 1,872 confirmed completed visits.
5. **SDTM conformance:** these are released, aggregated grade summaries rather than complete event-level AE histories. Without reliable parent event/exposure records and necessary linkage metadata, this is **provisional FA-aligned output**, not a claim of submission-ready FA. Potential FA/AE modeling and linking remain review items in Q09.

## Verification and next steps

Checks in the production code enforce 234 unique participants, valid grades, 11 records per participant, 51 source endpoint events, 7 assessor disagreements and 12 final/cycle maximum discrepancies. The independent QC script checks every exported grade against its specific source column, identifier, visit label, assessor qualifiers and the final-grade flag.

Day 4 will extend the FA output with source M24–M27 (capecitabine modification, HFS threshold onset times, and randomized-treatment compliance). Day 5 will evaluate the remaining maximum-toxicity grade summaries and finalize the combined FA, subject to the unresolved event-modeling limitations.
