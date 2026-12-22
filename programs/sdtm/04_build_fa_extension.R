# GLORIOUS | Day 4 | Extend provisional FA with maps M24-M27.

# Output: data/sdtm/fa_extension.csv.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
fa3 <- read.csv("data/sdtm/fa_hfs.csv", colClasses = "character", na.strings = "")

fields <- c(
  "HFS_related_reduction_or_discontinuation_of_capecitabine",
  "Non_HFS_related_reduction_or_discontinuation_of_capecitabine",
  "Initiation_day_of_grade_2_and_3_HFS",
  "Compliance_of_methylcobalamin_or_placebo"
)
stopifnot(
  all(c("ID", "outcome", fields) %in% names(raw)),
  all(c("STUDYID", "SUBJID", "USUBJID") %in% names(dm)),
  nrow(raw) == 234L, nrow(dm) == 234L, nrow(fa3) == 2574L,
  !anyNA(raw$ID), !anyDuplicated(raw$ID),
  !anyNA(dm$USUBJID), !anyDuplicated(dm$USUBJID),
  setequal(as.character(raw$ID), dm$SUBJID),
  all(dm$STUDYID == "GLORIOUS"),
  identical(sort(unique(fa3$USUBJID)), sort(dm$USUBJID)),
  all(fa3$DOMAIN == "FA"),
  !anyDuplicated(fa3[c("USUBJID", "FASEQ")])
)

# Align the released source to validated DM subject order.
raw <- raw[match(dm$SUBJID, as.character(raw$ID)), , drop = FALSE]
n <- nrow(dm)

# A literal 'NA' in either modification column is an observed NO MODIFICATION.
# A genuinely blank cell (R NA) must remain unknown and is not recoded.
mod_decode <- c(
  "NA" = "NO MODIFICATION", "25" = "25% DOSE REDUCTION",
  "50" = "50% DOSE REDUCTION", "100" = "DISCONTINUED"
)
mod_hfs <- as.character(raw[[fields[1]]])
mod_other <- as.character(raw[[fields[2]]])
stopifnot(
  all(is.na(mod_hfs) | mod_hfs %in% names(mod_decode)),
  all(is.na(mod_other) | mod_other %in% names(mod_decode))
)

# Missing onset is 'NA' (not applicable: no grade >=2 HFS).
onset_text <- as.character(raw[[fields[3]]])
onset <- suppressWarnings(as.numeric(onset_text))
case <- !is.na(onset)
stopifnot(
  all(onset_text[!case] == "NA"),
  all(is.finite(onset[case]) & onset[case] > 0),
  identical(case, as.integer(raw$outcome) == 1L),
  sum(case) == 51L
)

compliance <- suppressWarnings(as.numeric(raw[[fields[4]]]))
stopifnot(!anyNA(compliance), all(is.finite(compliance)),
          all(compliance >= 0 & compliance <= 1))

# Compact number formatting for standardized numeric results.
num_text <- function(x) format(round(x, 8), scientific = FALSE, trim = TRUE)

# Each row represents one released subject-level summary, not an observed episode.
make_block <- function(map_id, idx, testcd, test, obj, cat, scat,
                       original, standard, standard_num = NA_real_,
                       original_unit = NA_character_, standard_unit = NA_character_) {
  len <- length(idx)
  data.frame(
    STUDYID  = dm$STUDYID[idx], DOMAIN = "FA", USUBJID = dm$USUBJID[idx],
    FASEQ = NA_integer_, FASPID = map_id,
    FATESTCD = testcd, FATEST = test, FAOBJ = obj,
    FACAT = cat, FASCAT = scat,
    FAORRES = original, FAORRESU = rep(original_unit, length.out = len),
    FASTRESC = standard,
    FASTRESN = rep(standard_num, length.out = len),
    FASTRESU = rep(standard_unit, length.out = len),
    FACOLSRT = NA_character_, FAACPTFL = NA_character_,
    FAEVAL = NA_character_, FAEVALID = NA_character_,
    VISITNUM = NA_integer_, VISIT = NA_character_,
    FADTC = NA_character_, FAMETHOD = NA_character_,
    stringsAsFactors = FALSE
  )
}

m24 <- make_block("M24", seq_len(n), "CAPMOD", "Capecitabine Modification",
                  "CAPECITABINE", "TREATMENT SUMMARY", "HFS-RELATED",
                  mod_hfs, unname(mod_decode[mod_hfs]))
m25 <- make_block("M25", seq_len(n), "CAPMOD", "Capecitabine Modification",
                  "CAPECITABINE", "TREATMENT SUMMARY", "NON-HFS-RELATED",
                  mod_other, unname(mod_decode[mod_other]))
m26 <- make_block("M26", which(case), "HFS2TIME", "Time to Grade 2 or 3 HFS",
                  "GRADE 2 OR 3 HFS", "HFS ONSET", NA_character_,
                  onset_text[case], num_text(onset[case]), onset[case],
                  "DAYS", "DAYS")
m27 <- make_block("M27", seq_len(n), "TRTCOMP", "Treatment Compliance",
                  "RANDOMIZED STUDY TREATMENT", "TREATMENT SUMMARY", NA_character_,
                  as.character(raw[[fields[4]]]),
                  num_text(100 * compliance), 100 * compliance,
                  NA_character_, "%")

# Append in map order, assign consecutive within-subject FASEQ values.
# For noncases M26 is absent, so M27 has FASEQ=14 rather than 15.
fa4 <- rbind(fa3, m24, m25, m26, m27)
fa4 <- fa4[order(match(fa4$USUBJID, dm$USUBJID),
                 as.integer(sub("^M", "", fa4$FASPID))), , drop = FALSE]
row.names(fa4) <- NULL
fa4$FASEQ <- as.character(ave(seq_len(nrow(fa4)), fa4$USUBJID,
                              FUN = seq_along))

# Ensure previously approved HFS results and their original sequence are unchanged.
unchanged <- fa4[fa4$FASPID %in% sprintf("M%02d", 13:23), names(fa3), drop = FALSE]
row.names(unchanged) <- NULL
stopifnot(
  identical(unchanged, fa3),
  nrow(fa4) == 2574L + 2L * n + sum(case) + n,
  !anyDuplicated(fa4[c("USUBJID", "FASEQ")]),
  !anyDuplicated(fa4[c("USUBJID", "FASPID")]),
  all(table(fa4$USUBJID) %in% c(14L, 15L)),
  all(is.na(fa4$FADTC))
)

dir.create("data/sdtm", recursive = TRUE, showWarnings = FALSE)
write.csv(fa4, "data/sdtm/fa_extension.csv", row.names = FALSE, na = "")
message("Day 4 provisional FA written: ", nrow(fa4),
        " total records (", nrow(fa4) - nrow(fa3), " added).")
