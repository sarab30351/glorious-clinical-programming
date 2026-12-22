# GLORIOUS Day 2 independent output checks.
# Run from the project root after 02_build_sc_ss.R.
library(readxl)
raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
sc <- read.csv("data/sdtm/sc.csv", colClasses = "character", na.strings = "")
ss <- read.csv("data/sdtm/ss.csv", colClasses = "character", na.strings = "")

i <- match(dm$SUBJID, as.character(raw$ID))
stopifnot(!anyNA(i), length(unique(i)) == 234L)

# IDs, domain membership, natural record grain, and sequence numbers.
stopifnot(
  nrow(sc) == nrow(ss), nrow(ss) == nrow(dm),
  identical(sc$USUBJID, dm$USUBJID),
  identical(ss$USUBJID, dm$USUBJID),
  all(sc$DOMAIN == "SC"), all(ss$DOMAIN == "SS"),
  anyDuplicated(sc$USUBJID) == 0L, anyDuplicated(ss$USUBJID) == 0L,
  all(sc$SCSEQ == "1"), all(ss$SSSEQ == "1")
)

# Original and standardized values agree with the unmodified Excel source.
stopifnot(
  identical(sc$SCORRES, as.character(raw$hr[i])),
  identical(sc$SCSTRESC, ifelse(raw$hr[i] == 0, "NEGATIVE", "POSITIVE")),
  all(sc$SCTESTCD == "HRSTAT"), all(sc$SCSPID == "M09"),
  identical(ss$SSORRES, as.character(raw$Death_status[i])),
  identical(ss$SSSTRESC, ifelse(raw$Death_status[i] == 0, "ALIVE", "DEAD")),
  all(ss$SSTESTCD == "SURVSTAT"), all(ss$SSSPID == "M32"),
  all(is.na(ss$VISITNUM))
)

# Date cross-check independent of the build script's date helper.
os_source <- raw$OS_follow_up_time[i]
expected_date <- if (inherits(os_source, "POSIXt") || inherits(os_source, "Date")) {
  as.Date(os_source)
} else {
  as.Date(as.numeric(os_source), origin = "1899-12-30")
}
dead <- raw$Death_status[i] == 1
stopifnot(
  identical(ss$SSDTC, format(expected_date, "%Y-%m-%d")),
  all(dm$DTHDTC[dead] == ss$SSDTC[dead]),
  all(is.na(dm$DTHDTC[!dead])),
  sum(dead) == 4L
)
message("Day 2 independent SC/SS checks passed.")
