# Independent source-to-output QC for baseline SDTM extension.

library(readxl)
raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
read_domain <- function(domain) {
  f <- file.path("data/sdtm", paste0(tolower(domain), ".csv"))
  stopifnot(file.exists(f))
  x <- read.csv(f, colClasses = "character", na.strings = "")
  stopifnot(all(x$DOMAIN == domain), all(x$STUDYID == "GLORIOUS"),
            !anyNA(x$USUBJID), !anyDuplicated(x$USUBJID),
            all(x$USUBJID %in% dm$USUBJID))
  x
}
rp <- read_domain("RP")
rs <- read_domain("RS")
cm <- read_domain("CM")
ec <- read_domain("EC")
stopifnot(nrow(raw) == 234L, nrow(dm) == 234L,
          !anyDuplicated(raw$ID), !anyDuplicated(dm$SUBJID),
          setequal(as.character(raw$ID), dm$SUBJID),
          nrow(rp) == 234L, nrow(rs) == 234L, nrow(cm) == 234L, nrow(ec) == 234L)

# Reconcile by subject ID, independently of the production script's row order.
idx <- match(dm$SUBJID, as.character(raw$ID))
stopifnot(!anyNA(idx))
src <- raw[idx, , drop = FALSE]
compare_ordered <- function(output, variable, expected) {
  j <- match(dm$USUBJID, output$USUBJID)
  stopifnot(!anyNA(j), length(j) == length(expected),
            identical(as.character(output[[variable]][j]), as.character(expected)))
}
compare_ordered(rp, "RPORRES", src$men)
compare_ordered(rp, "RPSTRESC", ifelse(src$men == 0, "PREMENOPAUSAL", "POSTMENOPAUSAL"))
compare_ordered(rs, "RSORRES", src$tnm)
compare_ordered(rs, "RSSTRESC", c("I", "II", "III")[src$tnm])
compare_ordered(ec, "ECDOSTOT", src$Capecitabine_start_dosage)

stopifnot(
  all(rp$RPTESTCD == "MENOSTAT"), all(rp$RPSPID == "M07"),
  all(rs$RSTESTCD == "BCSTAGE"), all(rs$RSSPID == "M08"),
  all(ec$ECTRT == "CAPECITABINE"), all(ec$ECDOSU == "mg"),
  all(ec$ECSPID == "M11"),
  !("ECTPT" %in% names(ec)),
  !("CMPRESP" %in% names(cm)),
  all(is.na(ec$ECDOSE)), all(is.na(ec$ECSTDTC)),
  all(is.na(ec$ECENDTC)), all(is.na(rs$RSDTC)),
  all(is.na(rp$RPDTC)),
  all(as.integer(rp$RPSEQ) == 1L), all(as.integer(rs$RSSEQ) == 1L),
  all(as.integer(ec$ECSEQ) == 1L),
  all(src$cap == as.integer(src$Capecitabine_start_dosage > 3000))
)

# Independently reconcile every participant, including source chemo=0.
stopifnot(
  nrow(cm) == nrow(dm),
  setequal(cm$USUBJID, dm$USUBJID),
  all(cm$CMCAT == "PRIOR ANTICANCER THERAPY"),
  all(cm$CMSPID == "M10"),
  all(as.integer(cm$CMSEQ) == 1L),
  sum(src$chemo == 0) == 17L,
  sum(cm$CMOCCUR == "N") == 17L,
  sum(cm$CMOCCUR == "Y") == 217L
)
compare_ordered(cm, "CMTRT", c("CHEMOTHERAPY", "ANTHRACYCLINE AND TAXANE", "TAXANE")[src$chemo + 1L])
compare_ordered(cm, "CMOCCUR", ifelse(src$chemo == 0, "N", "Y"))