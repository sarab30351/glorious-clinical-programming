# GLORIOUS | Day 6 | Independent source-to-QS reconciliation.

library(readxl)

src <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
qs <- read.csv("data/sdtm/qs.csv", colClasses = "character", na.strings = "")

fields <- c(
  "HF_QoL_at_baseline",
  "HF_QoL_at_the_end_of_cycle_4_of_capecitabine_treatment",
  "HF_QoL_at_the_end_of_capecitabine_treatment"
)
ids <- c("M33", "M36", "M39")
visits <- c("BASELINE", "END OF CYCLE 4", "END OF TREATMENT")
expected_columns <- c(
  "STUDYID", "DOMAIN", "USUBJID", "QSSEQ", "QSSPID", "QSTESTCD",
  "QSTEST", "QSCAT", "QSORRES", "QSSTRESC", "QSSTRESN", "QSSTAT",
  "QSREASND", "QSLOBXFL", "QSBLFL", "QSDRVFL", "VISITNUM", "VISIT", "QSDTC"
)

stopifnot(
  identical(names(qs), expected_columns),
  nrow(qs) == 702L, nrow(dm) == 234L, nrow(src) == 234L,
  all(c("ID", fields) %in% names(src)),
  all(qs$STUDYID == "GLORIOUS"), all(qs$DOMAIN == "QS"),
  setequal(unique(qs$USUBJID), dm$USUBJID),
  !anyDuplicated(qs[c("USUBJID", "QSSEQ")]),
  !anyDuplicated(qs[c("USUBJID", "QSSPID")]),
  all(table(qs$USUBJID) == 3L),
  all(qs$QSTESTCD == "HFQOL101"),
  all(qs$QSTEST == "HFQOL1-Daily Activity Total"),
  all(qs$QSCAT == "HF-QOL DAILY ACTIVITY"),
  all(is.na(qs$QSDTC)), all(is.na(qs$VISITNUM)),
  all(is.na(qs$QSLOBXFL)), all(is.na(qs$QSDRVFL)),
  !any(qs$QSSPID %in% c("M34", "M35", "M37", "M38", "M40", "M41"))
)

# Independently look up the source participant for every exported record.
for (j in seq_along(fields)) {
  block <- qs[qs$QSSPID == ids[j], , drop = FALSE]
  row_id <- match(block$USUBJID, paste0("GLORIOUS-", src$ID))
  stopifnot(
    nrow(block) == 234L, !anyNA(row_id),
    !anyDuplicated(block$USUBJID),
    all(block$VISIT == visits[j]),
    all(block$QSSEQ == as.character(j))
  )

  original <- as.character(src[[fields[j]]][row_id])
  stopifnot(!anyNA(original), all(nzchar(trimws(original))))
  not_done <- toupper(trimws(original)) == "NA"
  expected_result <- ifelse(not_done, NA_character_, original)
  reported <- block$QSORRES

  stopifnot(
    sum(not_done) == 4L,
    identical(reported, expected_result),
    identical(block$QSSTRESC, expected_result),
    identical(is.na(block$QSSTRESN), not_done),
    identical(is.na(block$QSSTAT), !not_done),
    identical(is.na(block$QSREASND), !not_done),
    all(block$QSSTAT[not_done] == "NOT DONE"),
    all(block$QSREASND[not_done] == "QUESTIONNAIRE NOT COMPLETED"),
    all(is.na(block$QSSTAT[!not_done])),
    all(is.na(block$QSREASND[!not_done])),
    all(as.numeric(block$QSSTRESN[!not_done]) == as.numeric(original[!not_done]))
  )
  if (j == 1L) {
    stopifnot(
      all(block$QSBLFL[!not_done] == "Y"),
      all(is.na(block$QSBLFL[not_done]))
    )
  } else {
    stopifnot(all(is.na(block$QSBLFL)))
  }
}

# Check the complete subject-level pattern independently of row order.
missing_rows <- qs[qs$QSSTAT == "NOT DONE" & !is.na(qs$QSSTAT), , drop = FALSE]
stopifnot(
  nrow(missing_rows) == 12L,
  length(unique(missing_rows$USUBJID)) == 4L,
  all(table(missing_rows$USUBJID) == 3L),
  sum(!is.na(qs$QSSTRESN)) == 690L,
  all(qs$QSORRES[!is.na(qs$QSORRES)] == qs$QSSTRESC[!is.na(qs$QSORRES)])
)

message("Day 6 QS QC passed: all 702 records reconciled with the source and DM.")
