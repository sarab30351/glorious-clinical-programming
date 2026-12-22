# GLORIOUS | Day 5 | Final provisional FA: add maximum toxicity grades M42-M56.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
fa4 <- read.csv("data/sdtm/fa_extension.csv", colClasses = "character", na.strings = "")

# Ordered mapping M42-M56: source column names are preserved exactly.
toxicity <- c(
  "Diarrhoea", "Nausea", "Fatigue", "Stomatitis", "Vomiting",
  "Leukopenia", "Neutropenia", "Anaemia", "Platelet count decreased",
  "Lymphopenia", "AST increased", "ALT increased",
  "Bilirubin level increased", "ALP increased", "Creatinine increased"
)
map_ids <- paste0("M", 42:56)
n <- nrow(dm)

stopifnot(
  n == 234L, nrow(raw) == n, nrow(fa4) == 3327L,
  all(c("ID", toxicity) %in% names(raw)),
  all(c("SUBJID", "STUDYID", "USUBJID") %in% names(dm)),
  !anyNA(raw$ID), !anyDuplicated(raw$ID),
  !anyNA(dm$USUBJID), !anyDuplicated(dm$USUBJID),
  all(dm$STUDYID == "GLORIOUS"),
  all(fa4$STUDYID == "GLORIOUS"), all(fa4$DOMAIN == "FA"),
  setequal(as.character(raw$ID), dm$SUBJID),
  setequal(fa4$USUBJID, dm$USUBJID),
  !anyDuplicated(fa4[c("USUBJID", "FASEQ")]),
  !anyDuplicated(fa4[c("USUBJID", "FASPID")]),
  setequal(fa4$FASPID, c(paste0("M", 13:27))),
  all(names(fa4) %in% c(
    "STUDYID", "DOMAIN", "USUBJID", "FASEQ", "FASPID", "FATESTCD",
    "FATEST", "FAOBJ", "FACAT", "FASCAT", "FAORRES", "FAORRESU",
    "FASTRESC", "FASTRESN", "FASTRESU", "FACOLSRT", "FAACPTFL",
    "FAEVAL", "FAEVALID", "VISITNUM", "VISIT", "FADTC", "FAMETHOD"
  ))
)

# Match source observations by participant ID, not by row position.
raw <- raw[match(dm$SUBJID, as.character(raw$ID)), , drop = FALSE]
stopifnot(identical(as.character(raw$ID), dm$SUBJID))

# The source describes one maximum NCI-CTCAE v5.0 grade per subject and term.
# Grade 0 must be retained; it is not an adverse-event episode.
make_toxicity <- function(field, map_id) {
  grade <- raw[[field]]
  stopifnot(
    !anyNA(grade), is.numeric(grade),
    all(is.finite(grade)), all(grade == floor(grade)),
    all(grade %in% 0:4)
  )
  original <- as.character(grade)
  data.frame(
    STUDYID = dm$STUDYID,
    DOMAIN = rep("FA", n),
    USUBJID = dm$USUBJID,
    FASEQ = rep(NA_character_, n),
    FASPID = rep(map_id, n),
    FATESTCD = rep("TOXGR", n),
    FATEST = rep("Toxicity Grade", n),
    FAOBJ = rep(toupper(field), n),
    FACAT = rep("TOXICITY ASSESSMENT", n),
    FASCAT = rep("RELEASED SUMMARY", n),
    FAORRES = original,
    FAORRESU = rep(NA_character_, n),
    FASTRESC = original,
    FASTRESN = original,
    FASTRESU = rep(NA_character_, n),
    FACOLSRT = rep("MAXIMUM", n),
    FAACPTFL = rep(NA_character_, n),
    FAEVAL = rep(NA_character_, n),
    FAEVALID = rep(NA_character_, n),
    VISITNUM = rep(NA_character_, n),
    VISIT = rep(NA_character_, n),
    FADTC = rep(NA_character_, n),
    FAMETHOD = rep("NCI-CTCAE V5.0", n),
    stringsAsFactors = FALSE
  )
}

new <- do.call(rbind, Map(make_toxicity, toxicity, map_ids))
stopifnot(identical(names(new), names(fa4)), nrow(new) == 3510L)

# Append in mapping order and keep prior FASEQ assignments unchanged.
fa <- rbind(fa4, new)
fa <- fa[order(match(fa$USUBJID, dm$USUBJID),
               as.integer(sub("^M", "", fa$FASPID))), , drop = FALSE]
row.names(fa) <- NULL
fa$FASEQ <- as.character(ave(seq_len(nrow(fa)), fa$USUBJID,
                           FUN = seq_along))

prior <- fa[fa$FASPID %in% paste0("M", 13:27), names(fa4), drop = FALSE]
row.names(prior) <- NULL
new_check <- fa[fa$FASPID %in% map_ids, , drop = FALSE]
stopifnot(
  identical(prior, fa4),
  nrow(fa) == 6837L,
  nrow(new_check) == 3510L,
  sum(as.numeric(new_check$FASTRESN) > 0) == 639L,
  sum(as.numeric(new_check$FASTRESN) == 4) == 1L,
  !anyDuplicated(fa[c("USUBJID", "FASEQ")]),
  !anyDuplicated(fa[c("USUBJID", "FASPID")]),
  all(table(fa$USUBJID) %in% c(29L, 30L)),
  all(is.na(new_check$FADTC))
)

dir.create("data/sdtm", showWarnings = FALSE, recursive = TRUE)
write.csv(fa, "data/sdtm/fa.csv", row.names = FALSE, na = "")
message("Day 5 FA written: 6,837 records (3,510 added; 3,327 retained).")
