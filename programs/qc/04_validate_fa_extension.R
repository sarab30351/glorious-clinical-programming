# GLORIOUS | Day 4 | Independent source-to-output QC for maps M24-M27.


library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
prior <- read.csv("data/sdtm/fa_hfs.csv", colClasses = "character", na.strings = "")
fa <- read.csv("data/sdtm/fa_extension.csv", colClasses = "character", na.strings = "")

stopifnot(
  nrow(fa) == 3327L, nrow(prior) == 2574L,
  identical(names(fa), names(prior)),
  all(fa$STUDYID == "GLORIOUS"), all(fa$DOMAIN == "FA"),
  identical(sort(unique(fa$USUBJID)), sort(dm$USUBJID)),
  !anyDuplicated(fa[c("USUBJID", "FASEQ")]),
  !anyDuplicated(fa[c("USUBJID", "FASPID")]),
  all(is.na(fa$FADTC))
)

# Independently check Day 3 records have not changed.
prev_out <- fa[fa$FASPID %in% sprintf("M%02d", 13:23), , drop = FALSE]
row.names(prev_out) <- NULL
stopifnot(identical(prev_out, prior))

id <- paste0("GLORIOUS-", raw$ID)
source_idx <- function(block) {
  pos <- match(block$USUBJID, id)
  stopifnot(!anyNA(pos), !anyDuplicated(block$USUBJID))
  pos
}
block <- function(map_id, expected_n) {
  x <- fa[fa$FASPID == map_id, , drop = FALSE]
  stopifnot(nrow(x) == expected_n)
  x
}

# Two independent source-column checks for CAPMOD.
fields <- c(
  "HFS_related_reduction_or_discontinuation_of_capecitabine",
  "Non_HFS_related_reduction_or_discontinuation_of_capecitabine"
)
expected_label <- c(
  "NA" = "NO MODIFICATION", "25" = "25% DOSE REDUCTION",
  "50" = "50% DOSE REDUCTION", "100" = "DISCONTINUED"
)
for (i in seq_along(fields)) {
  x <- block(paste0("M", 23 + i), 234L)
  actual_source <- as.character(raw[[fields[i]]][source_idx(x)])
  stopifnot(
    identical(x$FAORRES, actual_source),
    identical(x$FASTRESC, unname(expected_label[actual_source])),
    all(x$FATESTCD == "CAPMOD"),
    all(x$FATEST == "Capecitabine Modification"),
    all(x$FAOBJ == "CAPECITABINE"),
    all(x$FACAT == "TREATMENT SUMMARY"),
    all(x$FASCAT == if (i == 1L) "HFS-RELATED" else "NON-HFS-RELATED"),
    all(is.na(x$FASTRESN)), all(is.na(x$FASTRESU)),
    all(is.na(x$FAORRESU))
  )
}
stopifnot(
  sum(as.character(raw[[fields[1]]]) != "NA") == 25L,
  sum(as.character(raw[[fields[2]]]) != "NA") == 6L
)

# Only observed grade >=2 events receive an onset-result record.
onset_field <- "Initiation_day_of_grade_2_and_3_HFS"
onset_source <- as.character(raw[[onset_field]])
onset_numeric <- suppressWarnings(as.numeric(onset_source))
case <- !is.na(onset_numeric)
onset <- block("M26", 51L)
idx <- source_idx(onset)
stopifnot(
  all(!is.na(onset_numeric[idx])),
  all(raw$outcome[idx] == 1),
  identical(sort(onset$USUBJID), sort(id[case])),
  identical(onset$FAORRES, onset_source[idx]),
  isTRUE(all.equal(as.numeric(onset$FASTRESN), onset_numeric[idx])),
  isTRUE(all.equal(as.numeric(onset$FASTRESC), onset_numeric[idx])),
  all(onset$FATESTCD == "HFS2TIME"),
  all(onset$FAORRESU == "DAYS"),
  all(onset$FASTRESU == "DAYS"),
  all(onset$FACAT == "HFS ONSET"),
  all(is.na(onset$FASCAT))
)
stopifnot(sum(case) == 51L, all(onset_source[!case] == "NA"))

# Compare each reported adherence fraction to standardized percentage.
comp_field <- "Compliance_of_methylcobalamin_or_placebo"
comp <- block("M27", 234L)
idx <- source_idx(comp)
fractions <- as.numeric(raw[[comp_field]][idx])
stopifnot(
  identical(comp$FAORRES, as.character(raw[[comp_field]][idx])),
  isTRUE(all.equal(as.numeric(comp$FASTRESN), 100 * fractions)),
  isTRUE(all.equal(as.numeric(comp$FASTRESC), 100 * fractions)),
  all(comp$FATESTCD == "TRTCOMP"),
  all(comp$FATEST == "Treatment Compliance"),
  all(comp$FAOBJ == "RANDOMIZED STUDY TREATMENT"),
  all(comp$FASTRESU == "%"),
  all(is.na(comp$FAORRESU)),
  all(is.na(comp$FASCAT))
)
stopifnot(
  abs(mean(as.numeric(comp$FASTRESN)) - 98.52576923) < 1e-6,
  sum(as.numeric(comp$FASTRESN) < 80) == 4L,
  sum(fa$FASPID == "M24") == 234L,
  sum(fa$FASPID == "M25") == 234L,
  sum(fa$FASPID == "M26") == 51L,
  sum(fa$FASPID == "M27") == 234L,
  all(is.na(fa$VISIT[fa$FASPID %in% paste0("M", 24:27)])),
  all(is.na(fa$FAMETHOD[fa$FASPID %in% paste0("M", 24:27)]))
)

# Sequence must be consecutive within subject, including those without M26.
for (subject in dm$USUBJID) {
  x <- fa[fa$USUBJID == subject, , drop = FALSE]
  stopifnot(identical(as.integer(x$FASEQ), seq_len(nrow(x))))
}
message("Day 4 FA QC passed: 753 added records; 3,327 total; Day 3 unchanged.")
