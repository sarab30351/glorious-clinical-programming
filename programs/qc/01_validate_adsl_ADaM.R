# GLORIOUS: independent ADSL QC against current SDTM input CSVs.

check_glorious_adsl <- function() {
  read_csv <- function(path) {
    if (!file.exists(path)) stop("ADSL QC: missing ", path, call. = FALSE)
    read.csv(path, colClasses = "character", na.strings = "",
             check.names = FALSE, stringsAsFactors = FALSE)
  }
  check <- function(ok, label) if (!isTRUE(ok)) stop("ADSL QC failed: ", label, call. = FALSE)
  equal <- function(actual, expected, label) {
    check(identical(actual, expected), label)
  }
  equal_num <- function(actual, expected, label, tolerance = 1e-8) {
    a <- suppressWarnings(as.numeric(actual))
    b <- suppressWarnings(as.numeric(expected))
    check(length(a) == length(b) && all(is.finite(a)) && all(is.finite(b)) &&
            all(abs(a - b) <= tolerance), label)
  }
  align <- function(x, selector, ids, label) {
    check("USUBJID" %in% names(x), paste(label, "missing USUBJID"))
    y <- x[which(selector %in% TRUE), , drop = FALSE]
    check(nrow(y) == length(ids) && !anyNA(y$USUBJID) &&
            !anyDuplicated(y$USUBJID) && setequal(y$USUBJID, ids),
          paste(label, "unique subject coverage"))
    y[match(ids, y$USUBJID), , drop = FALSE]
  }

  path <- function(name) file.path("data", "sdtm", paste0(name, ".csv"))
  adsl <- read_csv(file.path("data", "adam", "adsl.csv"))
  dm <- read_csv(path("dm"))
  sc <- read_csv(path("sc"))
  fa <- read_csv(path("fa"))
  rp <- read_csv(path("rp"))
  rs <- read_csv(path("rs"))
  cm <- read_csv(path("cm"))
  ec <- read_csv(path("ec"))
  ss <- read_csv(path("ss"))

  required <- c("STUDYID", "USUBJID", "SUBJID", "SITEID", "AGE", "AGEU",
                "AGEGR1", "AGEGR1N", "HRSTAT", "HRSTATN", "ARMCD", "ARM",
                "TRT01P", "TRT01PN", "TRT01A", "TRT01AN", "RANDDT",
                "DTHFL", "DTHDT", "COMPLPCT", "ITTFL", "PPFL", "SAFFL",
                "MENOSTAT", "MENOSTN", "TNMSTAGE", "TNMSTGN", "CHEMOGRP",
                "CHEMOGRN", "CAPDOSE", "CAPDOSU", "CAPGR1", "CAPGR1N")
  check(identical(names(adsl), required), "33 columns and column order")
  check(nrow(adsl) == 234L && !anyNA(adsl$USUBJID) &&
          !anyDuplicated(adsl$USUBJID) && setequal(adsl$USUBJID, dm$USUBJID),
        "234 distinct subject IDs")
  ids <- adsl$USUBJID
  dm <- align(dm, !is.na(dm$USUBJID), ids, "DM")
  hr <- align(sc, sc$SCTESTCD == "HRSTAT", ids, "SC HR")
  comp <- align(fa, fa$FATESTCD == "TRTCOMP" &
                  fa$FAOBJ == "RANDOMIZED STUDY TREATMENT", ids, "FA compliance")
  meno <- align(rp, rp$RPTESTCD == "MENOSTAT", ids, "RP menopause")
  stage <- align(rs, rs$RSTESTCD == "BCSTAGE", ids, "RS stage")
  prior <- align(cm, cm$CMCAT == "PRIOR ANTICANCER THERAPY", ids, "CM chemotherapy")
  cap <- align(ec, ec$ECTRT == "CAPECITABINE", ids, "EC dose")
  surv <- align(ss, ss$SSTESTCD == "SURVSTAT", ids, "SS survival")

  for (name in c("STUDYID", "SUBJID", "SITEID", "AGEU", "ARMCD", "ARM"))
    equal(adsl[[name]], dm[[name]], paste("DM", name))
  equal(adsl$TRT01P, dm$ARM, "randomized treatment")
  equal(adsl$TRT01PN, ifelse(dm$ARMCD == "PBO", "0", "1"), "treatment code")
  equal_num(adsl$AGE, dm$AGE, "age")
  age <- as.numeric(dm$AGE)
  equal(adsl$AGEGR1, ifelse(age < 60, "<60", ">=60"), "age categories")
  equal(adsl$AGEGR1N, ifelse(age < 60, "0", "1"), "age category codes")
  equal(adsl$HRSTAT, ifelse(hr$SCORRES == "0", "NEGATIVE", "POSITIVE"), "HR status")
  equal(adsl$HRSTATN, hr$SCORRES, "HR status codes")
  equal(adsl$RANDDT, dm$RFSTDTC, "randomization date")
  equal(adsl$DTHFL, dm$DTHFL, "death flag")
  equal(adsl$DTHDT, dm$DTHDTC, "death date")

  # Validate using the ORIGINAL compliance fraction, not the build's FASTRESN.
  pct <- 100 * as.numeric(comp$FAORRES)
  equal_num(adsl$COMPLPCT, pct, "compliance percentage", tolerance = 0.05)
  equal(adsl$PPFL, ifelse(pct >= 80, "Y", "N"), "PP classification")
  check(all(adsl$ITTFL == "Y") && all(is.na(adsl$SAFFL)) &&
          all(is.na(adsl$TRT01A)) && all(is.na(adsl$TRT01AN)),
        "ITT, actual treatment, and safety flags")

  equal(adsl$MENOSTAT, ifelse(meno$RPORRES == "0", "PREMENOPAUSAL", "POSTMENOPAUSAL"),
        "menopause status")
  equal(adsl$MENOSTN, meno$RPORRES, "menopause code")
  equal(adsl$TNMSTAGE, c("I", "II", "III")[match(stage$RSORRES, c("1", "2", "3"))],
        "TNM stage")
  equal(adsl$TNMSTGN, stage$RSORRES, "TNM stage code")
  check(all(stage$RSCAT == "BREAST CANCER STAGING SYSTEM UNSPECIFIED"),
        "stage edition remains unspecified")

  chemo <- ifelse(prior$CMTRT == "CHEMOTHERAPY" & prior$CMOCCUR == "N", "NONE",
                  ifelse(prior$CMTRT == "TAXANE" & prior$CMOCCUR == "Y", "TAXANE",
                         ifelse(prior$CMTRT == "ANTHRACYCLINE AND TAXANE" &
                                  prior$CMOCCUR == "Y", "ANTHRACYCLINE AND TAXANE", NA_character_)))
  check(!anyNA(chemo), "chemotherapy categories")
  equal(adsl$CHEMOGRP, chemo, "chemotherapy group")
  equal(adsl$CHEMOGRN, as.character(match(chemo, c("NONE", "ANTHRACYCLINE AND TAXANE", "TAXANE")) - 1L),
        "chemotherapy group code")
  equal_num(adsl$CAPDOSE, as.numeric(cap$ECDOSTOT), "initial capecitabine dose")
  equal(adsl$CAPDOSU, rep("mg/day", 234L), "dose units")
  equal(adsl$CAPGR1, ifelse(as.numeric(cap$ECDOSTOT) <= 3000, "<=3000", ">3000"), "dose group")
  equal(adsl$CAPGR1N, ifelse(as.numeric(cap$ECDOSTOT) <= 3000, "0", "1"), "dose group code")

  check(all(!is.na(surv$SSSTRESC) &
              surv$SSSTRESC == ifelse(!is.na(adsl$DTHFL), "DEAD", "ALIVE")),
        "death status versus SS")
  check(sum(adsl$DTHFL == "Y", na.rm = TRUE) == 4L &&
          sum(adsl$PPFL == "Y") == 230L && sum(adsl$PPFL == "N") == 4L &&
          identical(as.integer(table(adsl$TRT01PN)), c(117L, 117L)) &&
          identical(as.integer(table(adsl$TRT01PN[adsl$PPFL == "Y"])), c(115L, 115L)),
        "population totals")
  # Reference totals for this public-data release; not general ADaM validation rules.
  check(identical(as.integer(table(adsl$MENOSTAT)), c(110L, 124L)) &&
          identical(as.integer(table(adsl$TNMSTAGE)), c(27L, 163L, 44L)) &&
          identical(as.integer(table(adsl$CHEMOGRP)), c(203L, 17L, 14L)) &&
          identical(as.integer(table(adsl$CAPGR1)), c(160L, 74L)),
        "baseline category totals")
  message("ADSL QC PASSED: 234 participants; 230 reconstructed PP; all 33 fields checked.")
  invisible(TRUE)
}

check_glorious_adsl()
