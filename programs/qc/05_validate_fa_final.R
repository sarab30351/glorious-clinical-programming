# GLORIOUS | Day 5 | Independent QC for final provisional FA.

# Checks source-to-output grades, unchanged Day 4 records, and all sequence keys.

library(readxl)

source_data <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
fa4 <- read.csv("data/sdtm/fa_extension.csv", colClasses = "character", na.strings = "")
fa <- read.csv("data/sdtm/fa.csv", colClasses = "character", na.strings = "")

fields <- c(
  "Diarrhoea", "Nausea", "Fatigue", "Stomatitis", "Vomiting",
  "Leukopenia", "Neutropenia", "Anaemia", "Platelet count decreased",
  "Lymphopenia", "AST increased", "ALT increased",
  "Bilirubin level increased", "ALP increased", "Creatinine increased"
)
ids <- paste0("M", 42:56)
subject_ids <- paste0("GLORIOUS-", as.character(source_data$ID))

stopifnot(
  identical(names(fa), names(fa4)),
  nrow(fa) == 6837L, nrow(fa4) == 3327L,
  length(unique(fa$USUBJID)) == 234L,
  setequal(fa$USUBJID, dm$USUBJID),
  all(fa$STUDYID == "GLORIOUS"), all(fa$DOMAIN == "FA"),
  !anyDuplicated(fa[c("USUBJID", "FASEQ")]),
  !anyDuplicated(fa[c("USUBJID", "FASPID")])
)

# Verify all previously approved records, including sequence numbers, unchanged.
prior <- fa[fa$FASPID %in% paste0("M", 13:27), , drop = FALSE]
row.names(prior) <- NULL
stopifnot(identical(prior, fa4))

# Source reconciliation is performed by subject identifier for every toxicity.
for (j in seq_along(fields)) {
  out <- fa[fa$FASPID == ids[j], , drop = FALSE]
  stopifnot(nrow(out) == 234L, !anyDuplicated(out$USUBJID))
  source_row <- match(out$USUBJID, subject_ids)
  stopifnot(!anyNA(source_row))
  original <- as.character(source_data[[fields[j]]][source_row])
  stopifnot(
    !anyNA(original),
    identical(out$FAORRES, original),
    identical(out$FASTRESC, original),
    identical(out$FASTRESN, original),
    all(out$FATESTCD == "TOXGR"),
    all(out$FATEST == "Toxicity Grade"),
    all(out$FAOBJ == toupper(fields[j])),
    all(out$FACAT == "TOXICITY ASSESSMENT"),
    all(out$FASCAT == "RELEASED SUMMARY"),
    all(out$FACOLSRT == "MAXIMUM"),
    all(out$FAMETHOD == "NCI-CTCAE V5.0"),
    all(is.na(out$FAORRESU)), all(is.na(out$FASTRESU)),
    all(is.na(out$FAACPTFL)), all(is.na(out$FAEVAL)),
    all(is.na(out$FAEVALID)), all(is.na(out$VISITNUM)),
    all(is.na(out$VISIT)), all(is.na(out$FADTC))
  )
}

new <- fa[fa$FASPID %in% ids, , drop = FALSE]
stopifnot(
  nrow(new) == 3510L,
  identical(sort(unique(new$FASPID)), sort(ids)),
  all(table(new$FASPID) == 234L),
  sum(as.numeric(new$FASTRESN) > 0) == 639L,
  sum(as.numeric(new$FASTRESN) == 0) == 2871L,
  sum(as.numeric(new$FASTRESN) == 4) == 1L,
  all(new$FAOBJ[as.numeric(new$FASTRESN) == 4] == "LYMPHOPENIA")
)

# Confirm continuous, per-subject FASEQ values and correct new map order.
for (subject in dm$USUBJID) {
  a <- fa[fa$USUBJID == subject, , drop = FALSE]
  b <- a[a$FASPID %in% ids, , drop = FALSE]
  stopifnot(
    identical(as.integer(a$FASEQ), seq_len(nrow(a))),
    identical(b$FASPID, ids),
    nrow(a) %in% c(29L, 30L)
  )
}

message("Day 5 FA QC passed: all 3,510 new grades match source; prior 3,327 records unchanged.")
message("FINAL STATUS: source-faithful provisional FA; event/exposure parent linkage remains unresolved.")
