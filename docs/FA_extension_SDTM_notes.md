# GLORIOUS | Day 4: FA extension (M24-M27)

## Scope

Add two capecitabine modification summaries, one adherence summary and, for the 51 participants with grade 2/3 HFS, a reported onset-time summary to the previously validated **provisional** FA dataset. No event episodes or actual treatment dates are created.

| Source field | Mapping ID | Records | Main mapping |
| --- | --- | ---: | --- |
| `HFS_related_reduction_or_discontinuation_of_capecitabine` | M24 | 234 | `CAPMOD`; `FASCAT=HFS-RELATED` |
| `Non_HFS_related_reduction_or_discontinuation_of_capecitabine` | M25 | 234 | `CAPMOD`; `FASCAT=NON-HFS-RELATED` |
| `Initiation_day_of_grade_2_and_3_HFS` | M26 | 51 | `HFS2TIME`; elapsed time in days |
| `Compliance_of_methylcobalamin_or_placebo` | M27 | 234 | `TRTCOMP`; fraction converted to percent |
| **New Day 4 records** | | **753** | |
| Retained Day 3 HFS assessments | M13–M23 | 2,574 | Unchanged |
| **Combined interim FA** | | **3,327** | |

## Transformations and safeguards

**Modification summaries (M24–M25).** The README defines a literal source `NA` as *no modification* for these two fields **only**. Keep the literal `NA` in `FAORRES` and set `FASTRESC=NO MODIFICATION`. Decode `25` to `25% DOSE REDUCTION`, `50` to `50% DOSE REDUCTION`, and `100` to `DISCONTINUED`. These are **categories**, not measured doses. `FASTRESN` and result units remain blank. An actual blank remains unknown. The source includes 25 HFS-related modifications (13 at 25%, 8 at 50%, 4 discontinuations) and 6 non-HFS-related modifications (5 at 25%, 1 discontinuation). These fields do not provide dose-modification dates or episode counts.

**Onset times (M26).** Exactly 51 participants have a numeric value (range 8–155 days), all with `outcome=1`. The other 183 have literal `NA` meaning the endpoint did not occur. Emit a numeric result only for the 51 cases; no fabricated event-free time or censoring record. `FAORRES`, `FASTRESC`, and `FASTRESN` preserve the reported elapsed days; `FAORRESU` and `FASTRESU` are `DAYS`. The protocol links onset to first capecitabine use, but first-dose dates are not released. Do **not** derive `FADTC`, `AESTDY`, a calendar onset date, or an analysis censoring time from `DM.RFSTDTC` (randomization).

**Compliance (M27).** Preserve the reported unitless fraction in `FAORRES` and set `FASTRESN=100*fraction`, `FASTRESC` to the corresponding character value, and `FASTRESU=%`. The source mean is 98.52577%, with four participants below 80% (source minimum 73.53%). Do not infer tablets taken, first/last dose dates, actual received arm, or per-protocol eligibility from this ratio alone.

**Identifier and sequence handling.** `USUBJID` comes from DM and `FASPID` is the mapping ID, not a real CRF identifier. Keep all earlier Day 3 values exactly. Assign consecutive `FASEQ` values in mapping order within each subject; therefore subjects with no M26 have M27 at sequence 14, and subjects with onset have M27 at sequence 15. All new `FADTC` and `VISIT` values are blank.

## SDTM limitations

FA is a Findings About domain, generally used to describe a parent intervention or event record. The public data are collapsed summaries and do not supply adequately traceable event/exposure records or parent identifiers. **This is SDTM-aligned exploratory reconstruction, not submission-conformant FA.** In particular, M26 is a reported elapsed time result, not a documented event start date. Do not interpret released `NA` modifiers outside their documented variable-specific context.

The exact protocol definition of the capecitabine modification endpoint remains unresolved (mapping query Q05), as do exposure dates (Q04), HFS onset reference and censoring (Q10), and the FA/AE parent-domain modeling issue (Q09). Do not silently resolve these in code.

The scripts verify 3,327 total records, 753 added records, exact source-to-result correspondence, unchanged Day 3 data, 51 onset records, and adherence scaling. They have not been executed in R in the creation environment; run them locally and retain console results.
