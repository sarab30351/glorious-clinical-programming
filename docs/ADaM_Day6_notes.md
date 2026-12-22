# Day 6: ADaM integration and validation

**Scope:** Final integration QC for the four GLORIOUS analysis datasets. No new analysis dataset is created; no existing build script, SDTM file, or SAP is changed.

| Dataset | Expected shape | Key |
|---|---|---|
| ADSL | 234 participants, 33 variables | `USUBJID` |
| ADHFS | 3,327 records, 15 parameters | `USUBJID + PARAMCD` |
| ADTTE | 468 records, 2 parameters | `USUBJID + PARAMCD` |
| ADQS | 2,106 records, 3 parameters × 3 visits | `USUBJID + PARAMCD + AVISITN` |

## What integration QC checks

- Identical subject rosters, treatment assignments, HR status, and population flags across all four datasets.
- Unique parameter keys and the expected number of analysis records.
- HFS primary status versus final grade; grade 2/3 counts; case-only onset; and secondary parameter coding.
- DFS and OS censoring direction (`CNSR=0` means event), follow-up durations, timing, and events by arm.
- ADQS score completeness, baseline propagation, change derivation, model flags, and *unverified* EORTC score labels.

These checks are separate from the Day 1–5 source-to-analysis QCs. A passing integration report alone is **not** sufficient for final sign-off if any individual QC failed.

## Qualifications carried forward

- **PP:** operational adherence-based reconstruction, not protocol-verified per-protocol eligibility.
- **Safety:** actual dose receipt remains unverified; `SAFFL` is missing.
- **ADHFS:** cycle assessment denominators and treatment modification timing cannot be reconstructed; HFS onset data are available only for cases.
- **ADTTE:** DFS uses the public release's event indicator and follow-up dates rather than full protocol censoring rules. Only eight DFS events and four deaths are present.
- **ADQS:** QLQ-C30/QLQ-BR23 total scoring is unverified; exact assessment dates and individual items are unavailable.
- **Software:** SAP §22 specifies SAS for primary analyses, with R validation. This R ADaM workflow does not itself satisfy the SAP's final analysis software plan.
