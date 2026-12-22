# ADHFS Day 3: secondary HFS endpoints

## Scope and design

Day 3 **extends the existing ADHFS**, preserving its primary parameter `HFS2PLUS` and final-grade parameter `HFSFINAL` unchanged (apart from adding blank `CYCLE` and `AVALU` columns). The dataset remains in the ADaM BDS shape, **one record per participant per parameter**. There is no new ADaM dataset or parallel repository.

The FA source identifier (`FASPID`) selects exactly one appropriate record per participant, except onset time, which is available only among HFS cases. Each row records `SRCDOM=FA`, its source column (`SRCVAR`), and the source `FASEQ` (`SRCSEQ`). ADSL provides study identifiers, randomized treatment, population flags, site and hormone receptor status.

## Parameters

| `PARAMCD` | `PARAMN` | FA source | `AVAL` | Interpretation |
|---|---:|---|---|---|
| `HFS2PLUS` | 1 | M15 | 0/1 | Primary: final grade 2 or 3 |
| `HFSFINAL` | 2 | M15 | 0–3 | Final accepted adjudicated grade |
| `HFSCYC1`–`HFSCYC8` | 3–10 | M16–M23 | 0–3 | Source-coded grade in cycles 1–8; **assessment availability unknown** |
| `HFS2ONLY` | 11 | M15 | 0/1 | Final adjudicated grade exactly 2 |
| `HFS3ONLY` | 12 | M15 | 0/1 | Final adjudicated grade exactly 3 |
| `HFSMOD` | 13 | M24 | 0/25/50/100 | HFS-related capecitabine modification, percent dose reduction/discontinuation |
| `NHFSMOD` | 14 | M25 | 0/25/50/100 | Non-HFS-related capecitabine modification |
| `HFSONSET` | 15 | M26 | Positive integer | Initiation day among 51 observed HFS cases; `AVALU=DAYS` |

- For `HFSMOD` and `NHFSMOD`, the source `FAORRES="NA"` means **NO MODIFICATION** and becomes `AVAL=0`, `AVALC="NO MODIFICATION"`. It is not missing. Values 25, 50 and 100 mean 25% reduction, 50% reduction and discontinuation. `SRCVAR=FAORRES` because `FASTRESN` is blank for these categories.
- The secondary binary flags are **exact-grade** outcomes: grade 3 is **not** included in `HFS2ONLY`; grade 2 is **not** included in `HFS3ONLY`. They do not replace the primary grade ≥2 endpoint.
- For HFS and cycle grades `SRCVAR=FASTRESN`; the build verifies the standardized and original grade agree.
- `CYCLE` is populated only for source cycle grades; `AVALU` is populated only for modifications (`PERCENT`) and onset (`DAYS`). The preexisting 20 columns and their values remain intact.
- `ANL01FL="Y"` is **only** for ITT participants with an observed `HFS2PLUS` result. All other parameter rows have missing `ANL01FL`.

## Expected released-data results

| Endpoint | Methylcobalamin (n=117) | Placebo (n=117) | Total |
|---|---:|---:|---:|
| Primary grade ≥2 | 17 | 34 | 51 |
| Final grade exactly 2 | 14 | 29 | 43 |
| Final grade exactly 3 | 3 | 5 | 8 |
| Any HFS-related modification (`HFSMOD>0`) | 9 | 16 | 25 |
| Any non-HFS modification (`NHFSMOD>0`) | 3 | 3 | 6 |
| HFS onset time available | 17 cases | 34 cases | 51 cases |

M15 has grades 0, 1, 2, 3 for 107, 76, 43 and 8 participants, respectively. The 25 HFS modifications consist of 13 dose reductions of 25%, 8 reductions of 50% and 4 discontinuations. The six non-HFS modifications consist of five 25% reductions and one discontinuation.

**Expected output:** 234 participants; 15 parameter codes; **3,327 rows** (14 parameters × 234 participants + 51 case-only onset records).

## Limitations and interpretation

1. **Cycle-specific grade is not confirmed assessment.** Every participant has 8 numerical cycle grades, including zeros, but there is no separate indicator of whether the assessment was performed. The published cycle denominators cannot simply be recovered by treating every numeric value as observed. The `HFSCYC1`–`HFSCYC8` parameters therefore preserve the **released source codes** for audit and limited descriptive review only. Do not run participant-level longitudinal treatment inference or report observed-assessment denominators without new evidence.
2. **Accepted final grade is authoritative for the primary endpoint.** It must not be replaced by the maximum of M16–M23 or dermatologist-specific grades. An apparent disagreement between a cycle and the final result is not automatically a data error.
3. **Modification timing is missing.** `HFSMOD` and `NHFSMOD` summarize whether/how much capecitabine was modified, but not when. They are descriptive; they cannot establish whether modification preceded HFS. Exact reproduction of a protocol-defined reduction/discontinuation endpoint needs a justified coding crosswalk.
4. **Onset information is available only for 51 cases.** `HFSONSET` supports descriptive case-only distributions (n, median, quartiles, range). There are no participant-specific censoring times for event-free participants, so no HFS Kaplan-Meier analysis or estimated median event time in the randomized population is defensible.
5. **Population flags are inherited.** `ITTFL` is based on randomization; `PPFL` is the Day 1 adherence-based reconstructed PP. This script does not redefine either population or treatment assignment.
6. **No treatment-effect estimates here.** The adjusted primary model, risk differences, confidence intervals and any supporting tests belong in subsequent statistical programming. Day 3 is ADaM construction, not a final TLF.

## SAP correspondence

- §11: non-HFS-related modification (`NHFSMOD`) and linked grade/cycle data for descriptive sensitivity review.
- §13.1: cycle-coded source grades (`HFSCYC1`–`HFSCYC8`) with no invented assessment denominator.
- §13.2: exact final grades 2 and 3 (`HFS2ONLY`, `HFS3ONLY`).
- §13.3: HFS-related capecitabine modification (`HFSMOD`).
- §14: case-only initiation times (`HFSONSET`).