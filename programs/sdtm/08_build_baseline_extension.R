# GLORIOUS: focused SDTM-aligned extension for SAP baseline variables.

library(readxl)

raw <- read_excel("data/raw/Anonymised_data.xlsx", na = "")
dm  <- read.csv("data/sdtm/dm.csv", colClasses = "character", na.strings = "")
needed <- c("ID", "men", "tnm", "chemo", "Capecitabine_start_dosage", "cap")
stopifnot(
  all(needed %in% names(raw)),
  all(c("STUDYID", "USUBJID", "SUBJID") %in% names(dm)),
  nrow(raw) == 234L, nrow(dm) == 234L,
  !anyNA(raw$ID), !anyDuplicated(raw$ID),
  !anyDuplicated(dm$SUBJID),
  setequal(as.character(raw$ID), dm$SUBJID),
  all(dm$STUDYID == "GLORIOUS"),
  !anyNA(raw$men), all(raw$men %in% 0:1),
  !anyNA(raw$tnm), all(raw$tnm %in% 1:3),
  !anyNA(raw$chemo), all(raw$chemo %in% 0:2),
  !anyNA(raw$Capecitabine_start_dosage),
  all(is.finite(raw$Capecitabine_start_dosage)),
  all(raw$Capecitabine_start_dosage > 0)
)

# Match the existing DM subject order; never use Excel row positions as IDs.
raw <- raw[match(dm$SUBJID, as.character(raw$ID)), , drop = FALSE]
stopifnot(identical(as.character(raw$ID), dm$SUBJID))

rp <- data.frame(
  STUDYID = dm$STUDYID, DOMAIN = "RP", USUBJID = dm$USUBJID,
  RPSEQ = 1L, RPSPID = "M07",
  RPTESTCD = "MENOSTAT", RPTEST = "Menopause Status",
  RPORRES = as.character(raw$men),
  RPSTRESC = c("PREMENOPAUSAL", "POSTMENOPAUSAL")[raw$men + 1L],
  RPDTC = NA_character_,
  stringsAsFactors = FALSE
)

# No staging system/edition is supplied. BCSTAGE and RSCAT are LOCAL,
# provisional terms, not claims of AJCC-coded clinical classification.
rs <- data.frame(
  STUDYID = dm$STUDYID, DOMAIN = "RS", USUBJID = dm$USUBJID,
  RSSEQ = 1L, RSSPID = "M08",
  RSTESTCD = "BCSTAGE", RSTEST = "Reported Breast Cancer Stage Group",
  RSCAT = "BREAST CANCER STAGING SYSTEM UNSPECIFIED",
  RSORRES = as.character(raw$tnm),
  RSSTRESC = c("I", "II", "III")[raw$tnm],
  RSDTC = NA_character_,
  stringsAsFactors = FALSE
)

# One category-level prior-chemotherapy record per participant (mapping M10).
# Source code 0 explicitly means no previous chemotherapy; do not infer
# that a specific drug was absent. CMPRESP remains unpopulated (CRF unknown).
cm <- data.frame(
  STUDYID = dm$STUDYID, DOMAIN = "CM", USUBJID = dm$USUBJID,
  CMSEQ = 1L, CMSPID = "M10",
  CMTRT = c("CHEMOTHERAPY", "ANTHRACYCLINE AND TAXANE", "TAXANE")[raw$chemo + 1L],
  CMCAT = "PRIOR ANTICANCER THERAPY",
  CMOCCUR = ifelse(raw$chemo == 0L, "N", "Y"),
  stringsAsFactors = FALSE
)

# Only the initial total daily amount is available. Do not infer an
# administered dose, first-dose date, treatment course, or exposure duration.
ec <- data.frame(
  STUDYID = dm$STUDYID, DOMAIN = "EC", USUBJID = dm$USUBJID,
  ECSEQ = 1L, ECSPID = "M11", ECTRT = "CAPECITABINE",
  ECDOSE = NA_real_, ECDOSTOT = as.numeric(raw$Capecitabine_start_dosage),
  ECDOSU = "mg",  # ECTPT omitted: not a planned administration time
  ECSTDTC = NA_character_, ECENDTC = NA_character_,
  stringsAsFactors = FALSE
)

stopifnot(
  nrow(rp) == 234L, nrow(rs) == 234L, nrow(cm) == 234L, nrow(ec) == 234L,
  all(rp$USUBJID == dm$USUBJID), all(rs$USUBJID == dm$USUBJID),
  all(ec$USUBJID == dm$USUBJID),
  identical(cm$USUBJID, dm$USUBJID),
  !anyDuplicated(cm$USUBJID),
  sum(cm$CMOCCUR == "N") == 17L,
  sum(cm$CMOCCUR == "Y") == 217L,
  all(!("CMPRESP" %in% names(cm))),
  all(!("ECTPT" %in% names(ec))),
  sum(rp$RPSTRESC == "PREMENOPAUSAL") == 124L,
  sum(rp$RPSTRESC == "POSTMENOPAUSAL") == 110L,
  sum(rs$RSSTRESC == "I") == 27L,
  sum(rs$RSSTRESC == "II") == 163L,
  sum(rs$RSSTRESC == "III") == 44L,
  sum(cm$CMTRT == "CHEMOTHERAPY") == 17L,
  sum(cm$CMTRT == "ANTHRACYCLINE AND TAXANE") == 203L,
  sum(cm$CMTRT == "TAXANE") == 14L,
  all(ec$ECDOSTOT > 0),
  all(is.na(ec$ECSTDTC)), all(is.na(ec$ECENDTC))
)

dir.create("data/sdtm", recursive = TRUE, showWarnings = FALSE)
for (nm in c("rp", "rs", "cm", "ec")) {
  write.csv(get(nm), file.path("data/sdtm", paste0(nm, ".csv")),
            row.names = FALSE, na = "")
}
message("Baseline extension created: RP=234, RS=234 (provisional), ",
        "CM=234 (including 17 N), EC=234 (provisional).")
