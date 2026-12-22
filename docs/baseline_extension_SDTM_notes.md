# GLORIOUS SDTM baseline extension

**Scope:** Mapping M07 (`men`), M08 (`tnm`), M10 (`chemo`), M11 (`Capecitabine_start_dosage`). Based on `SAP_v1.0` section 8, `GLORIOUS_CDISC_Mapping_v1.1.xlsx`, and SDTMIG v3.4. These are SDTM-aligned *public-data reconstructions*, not submission-ready datasets.

| Domain | Source | Output | Decision / remaining limitation |
|---|---|---:|---|
| RP | `men` | 234 | `MENOSTAT`: 0 = PREMENOPAUSAL, 1 = POSTMENOPAUSAL. No assessment date. |
| RS | `tnm` | 234 | Source stage groups 1/2/3 mapped to I/II/III. **`BCSTAGE` and `RSCAT` are local provisional terms.** The TNM system/edition and clinical/pathological basis are unknown; Q06 remains open. Not a verified AJCC classification. |
| CM | `chemo` | 217 | Source 1 = ANTHRACYCLINE AND TAXANE (203), source 2 = TAXANE (14). These are **reported treatment categories**, not drug-level records. Source 0 = no previous chemotherapy (17) produces **no CM record** under mapping M10/Q08; keep source 0 available and document derivation for ADSL. No dates or drug-level coding. |
| EC | `Capecitabine_start_dosage` | 234 | `ECDOSTOT` is the reported initial total daily dose in mg. No administration dates, per-dose amount, or confirmed scheduled/performed meaning. `ECMOOD` is intentionally omitted rather than guessed (Q04). No actual exposure dataset (EX) can be reconstructed. |

**Key ADaM implication:** The four variables can be source-reconciled and linked by `USUBJID`. RS and EC need explicit metadata qualifications. For the 17 people reporting no previous chemotherapy, absence of a CM row by itself does not prove a negative history; the original source code 0 supplies that evidence. Do not claim that CM alone recovers all three source `chemo` categories.

**Web-verified references:**
- CDISC SDTMIG v3.4: https://www.cdisc.org/standards/foundational/sdtmig/sdtmig-v3-4
- CDISC RP collection guidance: https://www.cdisc.org/standards/foundational/cdashig-v2-1
- CDISC EC example (scheduled versus performed): https://www.cdisc.org/kb/examples/pancreatic-cancer-study-treatment-infusion-acrf-110373406
- CDISC prior-treatment example: https://www.cdisc.org/kb/examples/prior-psoriasis-treatments-acrf-73160612
