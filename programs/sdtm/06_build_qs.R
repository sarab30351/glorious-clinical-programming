# GLORIOUS | Day 6 | HF-QoL questionnaire totals (provisional QS).

# Only HF-QoL totals are included; EORTC total-score mapping is on hold.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")

fields <- c(
  "HF_QoL_at_baseline",
  "HF_QoL_at_the_end_of_cycle_4_of_capecitabine_treatment",
  "HF_QoL_at_the_end_of_capecitabine_treatment"
)
map_ids <- c("M33", "M36", "M39")
visits <- c("BASELINE", "END OF CYCLE 4", "END OF TREATMENT")

stopifnot(
  nrow(raw) == 234L, nrow(dm) == 234L,
  all(c("ID", fields) %in% names(raw)),
  all(c("STUDYID", "SUBJID", "USUBJID") %in% names(dm)),
  !anyNA(raw$ID), !anyDuplicated(raw$ID),
  !anyNA(dm$SUBJID), !anyDuplicated(dm$SUBJID),
  !anyNA(dm$USUBJID), !anyDuplicated(dm$USUBJID),
  all(dm$STUDYID == "GLORIOUS"),
  setequal(as.character(raw$ID), dm$SUBJID),
  identical(dm$USUBJID, paste0("GLORIOUS-", dm$SUBJID))
)

# Align source records by study subject ID rather than spreadsheet row number.
raw <- raw[match(dm$SUBJID, as.character(raw$ID)), , drop = FALSE]
stopifnot(identical(as.character(raw$ID), dm$SUBJID))

make_visit <- function(field, map_id, visit) {
  value <- as.character(raw[[field]])
  # In this release, the literal text "NA" means questionnaire not completed.
  # A genuinely empty source cell is NOT automatically interpreted as "NOT DONE".
  stopifnot(!anyNA(value), all(nzchar(trimws(value))))
  not_done <- toupper(trimws(value)) == "NA"
  score <- suppressWarnings(as.numeric(value))
  stopifnot(
    all(is.na(score[not_done])),
    all(is.finite(score[!not_done])),
    all(score[!not_done] >= 0)
  )
  result <- ifelse(not_done, NA_character_, value)

  data.frame(
    STUDYID = dm$STUDYID,
    DOMAIN = "QS",
    USUBJID = dm$USUBJID,
    QSSEQ = NA_integer_,
    QSSPID = map_id,
    QSTESTCD = "HFQOL101",                  # Study-local total-score code.
    QSTEST = "HFQOL1-Daily Activity Total",
    QSCAT = "HF-QOL DAILY ACTIVITY",
    QSORRES = result,                       # Released total, not rescored.
    QSSTRESC = result,
    QSSTRESN = score,
    QSSTAT = ifelse(not_done, "NOT DONE", NA_character_),
    QSREASND = ifelse(not_done, "QUESTIONNAIRE NOT COMPLETED", NA_character_),
    QSLOBXFL = NA_character_,              # Actual exposure time unavailable.
    QSBLFL = ifelse(visit == "BASELINE" & !not_done, "Y", NA_character_),
    QSDRVFL = NA_character_,               # No score is derived here.
    VISITNUM = NA_real_,                   # No defined trial visit numbering.
    VISIT = visit,
    QSDTC = NA_character_,                 # No actual assessment dates.
    stringsAsFactors = FALSE
  )
}

qs <- do.call(rbind, Map(make_visit, fields, map_ids, visits))
qs <- qs[order(match(qs$USUBJID, dm$USUBJID),
               match(qs$QSSPID, map_ids)), , drop = FALSE]
row.names(qs) <- NULL
qs$QSSEQ <- as.integer(ave(seq_len(nrow(qs)), qs$USUBJID, FUN = seq_along))

# Source-specific acceptance checks. These are not full CDISC conformance checks.
stopifnot(
  nrow(qs) == 702L,
  identical(unique(qs$USUBJID), dm$USUBJID),
  !anyDuplicated(qs[c("USUBJID", "QSSEQ")]),
  !anyDuplicated(qs[c("USUBJID", "QSSPID")]),
  all(table(qs$USUBJID) == 3L),
  all(qs$QSSEQ %in% 1:3),
  all(qs$QSTESTCD == "HFQOL101"),
  sum(qs$QSSTAT == "NOT DONE", na.rm = TRUE) == 12L,
  sum(!is.na(qs$QSSTRESN)) == 690L,
  all(is.na(qs$QSORRES) == is.na(qs$QSSTRESN)),
  all(is.na(qs$QSDTC)), all(is.na(qs$VISITNUM)),
  all(is.na(qs$QSLOBXFL)), all(is.na(qs$QSDRVFL)),
  max(nchar(qs$QSTESTCD)) <= 8L,
  max(nchar(qs$QSTEST)) <= 40L
)

dir.create("data/sdtm", recursive = TRUE, showWarnings = FALSE)
write.csv(qs, "data/sdtm/qs.csv", row.names = FALSE, na = "")
message("Day 6 QS written: 702 rows; 690 scores, 12 documented noncompletions.")
