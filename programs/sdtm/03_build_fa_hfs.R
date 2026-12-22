# GLORIOUS | Day 3 | HFS grade summaries in FA
# Source mapping: M13-M23, queries Q01-Q03.

# Output is a PARTIAL FA file.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")

hfs_cols <- c(
  "HFS_grade_by_doctor1", "HFS_grade_by_doctor2", "Final_HFS_grade",
  paste0("HFS_grade_at_cycle", 1:8)
)

stopifnot(
  all(c("ID", "outcome", hfs_cols) %in% names(raw)),
  all(c("STUDYID", "SUBJID", "USUBJID") %in% names(dm)),
  nrow(raw) == 234L, nrow(dm) == 234L,
  !anyNA(raw$ID), anyDuplicated(raw$ID) == 0L,
  !anyNA(dm$USUBJID), anyDuplicated(dm$USUBJID) == 0L,
  setequal(as.character(raw$ID), dm$SUBJID),
  all(dm$STUDYID == "GLORIOUS"),
  all(vapply(raw[hfs_cols], is.numeric, logical(1)))
)

# Use the validated DM subject order, not the original Excel row order.
raw <- raw[match(dm$SUBJID, as.character(raw$ID)), , drop = FALSE]
grades <- as.matrix(raw[hfs_cols])
stopifnot(!anyNA(grades), all(grades %in% 0:3))

# One record for each of 3 released summary grades and 8 named cycle grades.
# FASEQ 1:11 follows mapping IDs M13:M23, and remains stable when FA is extended.
blocks <- lapply(seq_along(hfs_cols), function(j) {
  is_cycle <- j > 3L
  cycle <- if (is_cycle) j - 3L else NA_integer_
  grade <- raw[[hfs_cols[j]]]
  data.frame(
    STUDYID   = dm$STUDYID,
    DOMAIN    = "FA",
    USUBJID   = dm$USUBJID,
    FASEQ     = as.integer(j),
    FASPID    = sprintf("M%02d", j + 12L),
    FATESTCD  = "TOXGR",
    FATEST    = "Toxicity Grade",
    FAOBJ     = "HAND-FOOT SYNDROME",
    FACAT     = "TOXICITY ASSESSMENT",
    FASCAT    = if (is_cycle) "CYCLE SUMMARY" else "RELEASED SUMMARY",
    FAORRES   = as.character(grade),
    FAORRESU  = NA_character_,
    FASTRESC  = as.character(grade),
    FASTRESN  = as.numeric(grade),
    FASTRESU  = NA_character_,
    FACOLSRT  = "MAXIMUM",
    FAACPTFL  = if (j == 3L) "Y" else NA_character_,
    FAEVAL    = if (j <= 2L) "INDEPENDENT ASSESSOR" else NA_character_,
    FAEVALID  = if (j <= 2L) paste("DERMATOLOGIST", j) else NA_character_,
    VISITNUM  = cycle,
    VISIT     = if (is_cycle) paste("CYCLE", cycle) else NA_character_,
    FADTC     = NA_character_,
    FAMETHOD  = "NCI-CTCAE V5.0",
    stringsAsFactors = FALSE
  )
})

fa <- do.call(rbind, blocks)
fa <- fa[order(match(fa$USUBJID, dm$USUBJID), fa$FASEQ), , drop = FALSE]
row.names(fa) <- NULL

# Build-time checks. Detailed independent source-to-output QC is in programs/qc/.
stopifnot(
  nrow(fa) == 234L * 11L,
  all(table(fa$USUBJID) == 11L),
  !anyDuplicated(fa[c("USUBJID", "FASEQ")]),
  sum(fa$FAACPTFL == "Y", na.rm = TRUE) == 234L,
  sum(as.integer(raw$Final_HFS_grade) >= 2) == 51L,
  all(as.integer(raw$Final_HFS_grade >= 2) == raw$outcome),
  sum(raw$HFS_grade_by_doctor1 != raw$HFS_grade_by_doctor2) == 7L,
  sum(raw$Final_HFS_grade != apply(grades[, 4:11, drop = FALSE], 1, max)) == 12L,
  all(is.na(fa$FADTC))
)

dir.create("data/sdtm", recursive = TRUE, showWarnings = FALSE)
write.csv(fa, "data/sdtm/fa_hfs.csv", row.names = FALSE, na = "")
message("Day 3 partial FA HFS file written: ", nrow(fa), " records; build checks passed.")
