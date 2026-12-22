# GLORIOUS | Day 3 | Independent QC of the partial FA HFS output.

# Reconciles every source grade with its emitted FA record.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm  <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
fa  <- read.csv("data/sdtm/fa_hfs.csv", colClasses = "character", na.strings = "")

fields <- c(
  "HFS_grade_by_doctor1", "HFS_grade_by_doctor2", "Final_HFS_grade",
  paste0("HFS_grade_at_cycle", 1:8)
)
required <- c(
  "STUDYID", "DOMAIN", "USUBJID", "FASEQ", "FASPID", "FATESTCD",
  "FATEST", "FAOBJ", "FACAT", "FASCAT", "FAORRES", "FASTRESC",
  "FASTRESN", "FACOLSRT", "FAACPTFL", "FAEVAL", "FAEVALID",
  "VISITNUM", "VISIT", "FADTC", "FAMETHOD"
)
stopifnot(
  all(required %in% names(fa)),
  all(c("ID", "outcome", fields) %in% names(raw)),
  nrow(fa) == 2574L,
  identical(sort(unique(fa$USUBJID)), sort(dm$USUBJID)),
  !anyDuplicated(fa[c("USUBJID", "FASEQ")]),
  all(fa$STUDYID == "GLORIOUS"), all(fa$DOMAIN == "FA"),
  all(fa$FATESTCD == "TOXGR"),
  all(fa$FAOBJ == "HAND-FOOT SYNDROME"),
  all(fa$FAMETHOD == "NCI-CTCAE V5.0"),
  all(fa$FACOLSRT == "MAXIMUM"),
  all(is.na(fa$FADTC)),
  all(is.na(fa$FAORRESU)), all(is.na(fa$FASTRESU))
)

# Match each mapping ID back to the corresponding original Excel field.
for (j in seq_along(fields)) {
  block <- fa[fa$FASPID == sprintf("M%02d", j + 12L), , drop = FALSE]
  source_row <- match(block$USUBJID, paste0("GLORIOUS-", raw$ID))
  stopifnot(
    nrow(block) == nrow(raw),
    !anyNA(source_row), !anyDuplicated(block$USUBJID),
    all(block$FASEQ == as.character(j)),
    identical(block$FAORRES, as.character(raw[[fields[j]]][source_row])),
    identical(block$FASTRESC, block$FAORRES),
    identical(as.numeric(block$FASTRESN), as.numeric(block$FAORRES))
  )
  if (j <= 3L) {
    stopifnot(
      all(block$FASCAT == "RELEASED SUMMARY"),
      all(is.na(block$VISIT)), all(is.na(block$VISITNUM))
    )
  } else {
    stopifnot(
      all(block$FASCAT == "CYCLE SUMMARY"),
      all(block$VISIT == paste("CYCLE", j - 3L)),
      all(block$VISITNUM == as.character(j - 3L))
    )
  }
  stopifnot(all(if (j == 3L) block$FAACPTFL == "Y" else is.na(block$FAACPTFL)))
  if (j <= 2L) {
    stopifnot(
      all(block$FAEVAL == "INDEPENDENT ASSESSOR"),
      all(block$FAEVALID == paste("DERMATOLOGIST", j))
    )
  } else {
    stopifnot(all(is.na(block$FAEVAL)), all(is.na(block$FAEVALID)))
  }
}

# The adjudicated source grade defines the endpoint.
stopifnot(
  sum(raw$Final_HFS_grade >= 2) == 51L,
  all(as.integer(raw$Final_HFS_grade >= 2) == raw$outcome),
  sum(raw$HFS_grade_by_doctor1 != raw$HFS_grade_by_doctor2) == 7L,
  sum(raw$Final_HFS_grade != do.call(pmax, raw[paste0("HFS_grade_at_cycle", 1:8)])) == 12L
)
message("Day 3 FA HFS QC passed: 2,574 source-grade records reconciled.")
