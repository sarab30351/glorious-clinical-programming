# GLORIOUS SDTM-aligned reconstruction: DM

# Source specification: GLORIOUS_CDISC_Mapping_v1.1.xlsx, maps M01/M03-M05/M28/M30/M32.

# SDTM v2.0 / SDTMIG v3.4 / controlled terminology 2026-03-27.
# Output is an interim CSV for review.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
required_source <- c("ID", "site", "treatment", "ages", "Randomization_time",
                     "OS_follow_up_time", "Death_status")
stopifnot(all(required_source %in% names(raw)))

to_iso_date <- function(x) {
  if (inherits(x, "POSIXt") || inherits(x, "Date")) {
    return(format(as.Date(x), "%Y-%m-%d"))
  }
  if (is.numeric(x)) {
    return(format(as.Date(x, origin = "1899-12-30"), "%Y-%m-%d"))
  }
  if (is.character(x)) {
    date <- as.Date(x, format = "%Y-%m-%d")
    if (any(!is.na(x) & is.na(date))) stop("Unrecognized date format")
    return(format(date, "%Y-%m-%d"))
  }
  stop("Unsupported source date type")
}


stopifnot(
  nrow(raw) == 234L,
  !anyNA(raw$ID), anyDuplicated(raw$ID) == 0L,
  !anyNA(raw$site), all(raw$site %in% 1:7),
  !anyNA(raw$treatment), all(raw$treatment %in% 0:1),
  !anyNA(raw$ages),
  !anyNA(raw$Death_status), all(raw$Death_status %in% 0:1)
)

randomized_date <- to_iso_date(raw$Randomization_time)
os_date <- to_iso_date(raw$OS_follow_up_time)
stopifnot(!anyNA(randomized_date), !anyNA(os_date))

id <- as.character(raw$ID)
dm <- data.frame(
  STUDYID   = "GLORIOUS",
  DOMAIN    = "DM",
  USUBJID   = paste0("GLORIOUS-", id),
  SUBJID    = id,
  RFSTDTC   = randomized_date,      
  RFENDTC   = NA_character_,
  RFXSTDTC  = NA_character_,
  RFXENDTC  = NA_character_,
  RFICDTC   = NA_character_,
  RFPENDTC  = NA_character_,
  DTHDTC    = ifelse(raw$Death_status == 1, os_date, NA_character_),
  DTHFL     = ifelse(raw$Death_status == 1, "Y", NA_character_),
  SITEID    = as.character(raw$site),
  AGE       = raw$ages,
  AGEU      = "YEARS",
  SEX       = NA_character_,        # Required by SDTM, unavailable in public data.
  RACE      = NA_character_,
  ARMCD     = ifelse(raw$treatment == 0, "PBO", "MEC"),
  ARM       = ifelse(raw$treatment == 0,
                     "Placebo + capecitabine", "Methylcobalamin + capecitabine"),
  ACTARMCD  = NA_character_,
  ACTARM    = NA_character_,
  ARMNRS    = NA_character_,
  ACTARMUD  = NA_character_,
  COUNTRY   = NA_character_,        # Required by SDTM, unavailable in public data.
  stringsAsFactors = FALSE
)
dm <- dm[order(as.integer(dm$SUBJID)), , drop = FALSE]
rownames(dm) <- NULL

# Domain-level QC. These checks run whenever the file is rebuilt.
stopifnot(
  nrow(dm) == 234L,
  anyDuplicated(dm$USUBJID) == 0L,
  sum(dm$ARMCD == "PBO") == 117L,
  sum(dm$ARMCD == "MEC") == 117L,
  sum(dm$DTHFL == "Y", na.rm = TRUE) == 4L,
  sum(!is.na(dm$DTHDTC)) == 4L,
  all(is.na(dm$DTHDTC) == is.na(dm$DTHFL)),
  all(is.na(dm$SEX)), all(is.na(dm$COUNTRY)),
  all(dm$AGEU == "YEARS")
)

dir.create("data/sdtm", recursive = TRUE, showWarnings = FALSE)
write.csv(dm, "data/sdtm/dm.csv", row.names = FALSE, na = "")
message("DM created for ", nrow(dm), " participants. Required SEX and COUNTRY are unavailable.")
