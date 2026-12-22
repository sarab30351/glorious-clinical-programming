# GLORIOUS: Day 2 SC and SS implementation notes

## Scope and dependencies

These two SDTM-aligned findings datasets follow the completed Day 1 DM build. Both contain **one record per source participant (234 each)**, joined via `DM.USUBJID`. This focused reconstruction follows `GLORIOUS_CDISC_Mapping_v1.1.xlsx`, mapping IDs **M09, M30 and M32**, SDTM v2.0, SDTMIG v3.4, and the supplied CT release dated 2026-03-27.

## SC: combined hormone receptor status

- Source: `hr`; 0 = negative (156 participants), 1 = positive (78 participants).
- `SCTESTCD = HRSTAT` is a **documented local test code**; `SCTEST = Hormone Receptor Status`; `SCCAT = BREAST CANCER`.
- `SCORRES` preserves the original source code as the literal character `0`/`1`.
- `SCSTRESC` is `NEGATIVE`/`POSITIVE`.
- `SCSEQ = 1` and `SCSPID = M09` for traceability.
- **No separate ER/PR assay values, percentages, technique, specimen information, or assessment date** can be reconstructed. `SCDTC`, `SCDY`, and visits are not populated. Mapping query Q07 remains open.

## SS: reported survival status

- Status source: `Death_status` (M32), 0 = alive (230 participants), 1 = dead (4 participants).
- Assessment-date source: `OS_follow_up_time` (M30); convert Excel date serial to YYYY-MM-DD.
- `SSTESTCD = SURVSTAT`, `SSTEST = Survival Status`, `SSORRES = 0/1`, `SSSTRESC = ALIVE/DEAD` using the supplied survival-status CT.
- `SSSEQ = 1`; `SSSPID = M32`. Date provenance M30 is documented here.
- `VISITNUM` is an expected variable in the mapping, but **blank** because no observed visit number exists. `SSDTC` is one reported last-known status/follow-up date, **not** a full visit or follow-up history.
- DM has `DTHFL = Y` and `DTHDTC = SSDTC` only for deceased participants. For living participants, death dates remain blank. No cause of death or precise survival history can be inferred.
- `RFSTDTC` in DM is **randomization**, by Day 1 project convention, not treatment initiation. The Day 2 script does not derive study-day values from actual exposure.

## Checks and implementation status

Source counts were independently checked: 234 participants, HR 156/78, and survival status 230/4. The script asserts one record per participant, cross-domain identifier agreement, original-to-standardized conversions, date ordering, and death-date agreement with DM. A separate R test script rechecks CSV outputs against the source workbook.

**Execution limitation:** The R scripts were authored but not executed here because R/Rscript is unavailable in the runtime. Local execution and output inspection remain necessary.

Requires the `readxl` package. Outputs `data/sdtm/sc.csv` and `data/sdtm/ss.csv`, both **interim CSV tabulations**
