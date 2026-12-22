# GLORIOUS SDTM-aligned reconstruction, Day 2: SC and SS.
# Source specification: GLORIOUS_CDISC_Mapping_v1.1.xlsx, M09, M30, M32.

# Interim review outputs.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm  <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")

required <- c("ID", "hr", "Death_status", "OS_follow_up_time")
stopifnot(
  all(required %in% names(raw)),
  all(c("STUDYID", "USUBJID", "SUBJID", "RFSTDTC", "DTHFL", "DTHDTC") %in% names(dm)),
  nrow(raw) == 234L, nrow(dm) == 234L,
  !anyNA(raw$ID), anyDuplicated(raw$ID) == 0L,
  !anyNA(raw$hr), all(raw$hr %in% 0:1),
  !anyNA(raw$Death_status), all(raw$Death_status %in% 0:1),
  anyDuplicated(dm$USUBJID) == 0L,
  all(dm$STUDYID == "GLORIOUS"),
  setequal(as.character(raw$ID), dm$SUBJID)
)

# Align every source value to the previously validated DM participant order.
raw <- raw[match(dm$SUBJID, as.character(raw$ID)), , drop = FALSE]
stopifnot(identical(as.character(raw$ID), dm$SUBJID))

# Excel dates may be read as POSIXct/Date or as serial numbers.
to_iso_date <- function(x) {
  if (inherits(x, "POSIXt") || inherits(x, "Date")) {
    d <- as.Date(x)
  } else if (is.numeric(x)) {
    d <- as.Date(x, origin = "1899-12-30")
  } else if (is.character(x)) {
    d <- as.Date(x, format = "%Y-%m-%d")
  } else stop("Unsupported OS follow-up date type")
  if (anyNA(d)) stop("Missing or invalid OS follow-up date")
  format(d, "%Y-%m-%d")
}

os_date <- to_iso_date(raw$OS_follow_up_time)

# SC: the released COMBINED hormone-receptor status, not individual ER/PR assays.
sc <- data.frame(
  STUDYID  = dm$STUDYID,
  DOMAIN   = "SC",
  USUBJID  = dm$USUBJID,
  SCSEQ    = 1L,
  SCSPID   = "M09",
  SCTESTCD = "HRSTAT",                # Documented study-local test code.
  SCTEST   = "Hormone Receptor Status",
  SCCAT    = "BREAST CANCER",
  SCORRES  = as.character(raw$hr),    # Preserve the source 0/1 code.
  SCSTRESC = ifelse(raw$hr == 0, "NEGATIVE", "POSITIVE"),
  stringsAsFactors = FALSE
)

# SS: one reported overall-survival status at the source OS follow-up date.
# The status is not a series of visits; no visit numbers are reconstructed.
ss <- data.frame(
  STUDYID  = dm$STUDYID,
  DOMAIN   = "SS",
  USUBJID  = dm$USUBJID,
  SSSEQ    = 1L,
  SSSPID   = "M32",                   # Status: M32; date: M30.
  SSTESTCD = "SURVSTAT",
  SSTEST   = "Survival Status",
  SSORRES  = as.character(raw$Death_status),
  SSSTRESC = ifelse(raw$Death_status == 0, "ALIVE", "DEAD"),
  VISITNUM = NA_real_,                # Expected, but no observed visit number.
  SSDTC    = os_date,
  stringsAsFactors = FALSE
)

# Checks against the frozen public release and the Day 1 DM dataset.
dead <- raw$Death_status == 1
stopifnot(
  nrow(sc) == 234L, nrow(ss) == 234L,
  identical(sc$USUBJID, dm$USUBJID),
  identical(ss$USUBJID, dm$USUBJID),
  all(sc$SCSEQ == 1L), all(ss$SSSEQ == 1L),
  sum(sc$SCSTRESC == "NEGATIVE") == 156L,
  sum(sc$SCSTRESC == "POSITIVE") == 78L,
  sum(ss$SSSTRESC == "ALIVE") == 230L,
  sum(ss$SSSTRESC == "DEAD") == 4L,
  all(as.Date(ss$SSDTC) >= as.Date(dm$RFSTDTC)),
  all(dm$DTHDTC[dead] == ss$SSDTC[dead]),
  all(is.na(dm$DTHDTC[!dead])),
  all(dm$DTHFL[dead] == "Y"),
  all(is.na(dm$DTHFL[!dead])),
  all(is.na(ss$VISITNUM))
)

dir.create("data/sdtm", recursive = TRUE, showWarnings = FALSE)
write.csv(sc, "data/sdtm/sc.csv", row.names = FALSE, na = "")
write.csv(ss, "data/sdtm/ss.csv", row.names = FALSE, na = "")
message("SC and SS written: 234 participants each; checks passed.")
