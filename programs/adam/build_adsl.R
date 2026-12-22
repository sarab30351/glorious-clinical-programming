# GLORIOUS: build ADSL from the existing SDTM CSVs.

build_glorious_adsl <- function() {
  input_dir <- file.path("data", "sdtm")
  output <- file.path("data", "adam", "adsl.csv")
  check <- function(ok, msg) if (!isTRUE(ok)) stop("ADSL build: ", msg, call. = FALSE)

  read_sdtm <- function(name, columns) {
    path <- file.path(input_dir, paste0(name, ".csv"))
    check(file.exists(path), paste("missing", path, "(check getwd())"))
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    check(all(columns %in% names(x)), paste(name, "missing columns:",
                                           paste(setdiff(columns, names(x)), collapse = ", ")))
    x
  }

  # Require exactly one selected record per randomized participant.
  select_subject <- function(x, keep, ids, label) {
    y <- x[which(keep %in% TRUE), , drop = FALSE]
    check(nrow(y) == length(ids) && !anyNA(y$USUBJID) &&
            !anyDuplicated(y$USUBJID) && setequal(y$USUBJID, ids),
          paste(label, "has missing, duplicated, or unmatched participants"))
    y[match(ids, y$USUBJID), , drop = FALSE]
  }
  numeric_field <- function(x, label) {
    value <- suppressWarnings(as.numeric(x))
    check(all(is.finite(value)), paste(label, "contains a missing or invalid number"))
    value
  }
  date_field <- function(x, label) {
    check(all(is.na(x) | grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)),
          paste(label, "contains a non-ISO date"))
    value <- as.Date(x, format = "%Y-%m-%d")
    check(all(is.na(x) == is.na(value)), paste(label, "contains an invalid date"))
    value
  }

  dm <- read_sdtm("dm", c("STUDYID", "USUBJID", "SUBJID", "SITEID", "AGE", "AGEU",
                          "ARMCD", "ARM", "RFSTDTC", "DTHFL", "DTHDTC"))
  sc <- read_sdtm("sc", c("USUBJID", "SCTESTCD", "SCORRES", "SCSTRESC"))
  fa <- read_sdtm("fa", c("USUBJID", "FATESTCD", "FAOBJ", "FAORRES", "FASTRESN", "FASTRESU"))
  rp <- read_sdtm("rp", c("USUBJID", "RPTESTCD", "RPORRES", "RPSTRESC"))
  rs <- read_sdtm("rs", c("USUBJID", "RSTESTCD", "RSORRES", "RSSTRESC", "RSCAT"))
  cm <- read_sdtm("cm", c("USUBJID", "CMCAT", "CMTRT", "CMOCCUR"))
  ec <- read_sdtm("ec", c("USUBJID", "ECTRT", "ECDOSTOT", "ECDOSU"))

  check(nrow(dm) == 234L && !anyNA(dm$USUBJID) && !anyDuplicated(dm$USUBJID),
        "DM must contain 234 unique participants")
  ids <- dm$USUBJID
  check(all(!is.na(dm$STUDYID) & dm$STUDYID == "GLORIOUS") &&
          all(!is.na(dm$ARMCD) & dm$ARMCD %in% c("MEC", "PBO")) &&
          all(!is.na(dm$SITEID) & nzchar(dm$SITEID)) &&
          all(!is.na(dm$AGEU) & dm$AGEU == "YEARS"),
        "invalid study, arm, centre, or age unit in DM")
  arm_label <- ifelse(dm$ARMCD == "MEC", "Methylcobalamin + capecitabine",
                      "Placebo + capecitabine")
  check(all(!is.na(dm$ARM) & dm$ARM == arm_label), "ARM and ARMCD disagree")

  hr <- select_subject(sc, sc$SCTESTCD == "HRSTAT", ids, "SC.HRSTAT")
  comp <- select_subject(fa, fa$FATESTCD == "TRTCOMP" &
                          fa$FAOBJ == "RANDOMIZED STUDY TREATMENT", ids, "FA.TRTCOMP")
  meno <- select_subject(rp, rp$RPTESTCD == "MENOSTAT", ids, "RP.MENOSTAT")
  stage <- select_subject(rs, rs$RSTESTCD == "BCSTAGE", ids, "RS.BCSTAGE")
  prior <- select_subject(cm, cm$CMCAT == "PRIOR ANTICANCER THERAPY", ids, "CM.PRIOR")
  cap <- select_subject(ec, ec$ECTRT == "CAPECITABINE", ids, "EC.CAPECITABINE")

  check(all(!is.na(hr$SCORRES) & hr$SCORRES %in% c("0", "1")) &&
          all(hr$SCSTRESC == ifelse(hr$SCORRES == "0", "NEGATIVE", "POSITIVE")),
        "invalid hormone receptor codes")
  check(all(!is.na(meno$RPORRES) & meno$RPORRES %in% c("0", "1")) &&
          all(meno$RPSTRESC == ifelse(meno$RPORRES == "0", "PREMENOPAUSAL", "POSTMENOPAUSAL")),
        "invalid menopause codes")
  check(all(!is.na(stage$RSORRES) & stage$RSORRES %in% c("1", "2", "3")) &&
          all(stage$RSSTRESC == c("I", "II", "III")[match(stage$RSORRES, c("1", "2", "3"))]) &&
          all(stage$RSCAT == "BREAST CANCER STAGING SYSTEM UNSPECIFIED"),
        "invalid or unsupported stage values")

  chemo_group <- ifelse(prior$CMTRT == "CHEMOTHERAPY" & prior$CMOCCUR == "N", "NONE",
                        ifelse(prior$CMTRT == "ANTHRACYCLINE AND TAXANE" & prior$CMOCCUR == "Y",
                               "ANTHRACYCLINE AND TAXANE",
                               ifelse(prior$CMTRT == "TAXANE" & prior$CMOCCUR == "Y", "TAXANE", NA_character_)))
  check(!anyNA(chemo_group), "unexpected prior chemotherapy / occurrence values")
  chemo_code <- match(chemo_group, c("NONE", "ANTHRACYCLINE AND TAXANE", "TAXANE")) - 1L
  # The 17 explicit CM 'CHEMOTHERAPY / N' rows require mapping-v1.1 reconciliation.

  pct <- numeric_field(comp$FASTRESN, "FA.FASTRESN")
  fraction <- numeric_field(comp$FAORRES, "FA.FAORRES")
  check(all(comp$FASTRESU == "%") && all(pct >= 0 & pct <= 100) &&
          all(abs(pct - 100 * fraction) <= 0.05),
        "compliance units or fraction/percentage inconsistent")
  dose <- numeric_field(cap$ECDOSTOT, "EC.ECDOSTOT")
  check(all(dose > 0) && all(cap$ECDOSU == "mg"), "invalid initial daily capecitabine dose")
  age <- numeric_field(dm$AGE, "DM.AGE")
  rand_date <- date_field(dm$RFSTDTC, "DM.RFSTDTC")
  death_date <- date_field(dm$DTHDTC, "DM.DTHDTC")
  check(!anyNA(rand_date) &&
          all((!is.na(dm$DTHFL) & dm$DTHFL == "Y") == !is.na(death_date)),
        "randomization or death-date/flag inconsistency")

  # Subject-level dataset. Keep original v1 columns and append 10 baseline columns.
  adsl <- data.frame(
    STUDYID = dm$STUDYID, USUBJID = ids, SUBJID = dm$SUBJID, SITEID = dm$SITEID,
    AGE = age, AGEU = dm$AGEU,
    AGEGR1 = ifelse(age < 60, "<60", ">=60"), AGEGR1N = ifelse(age < 60, 0L, 1L),
    HRSTAT = hr$SCSTRESC, HRSTATN = as.integer(hr$SCORRES),
    ARMCD = dm$ARMCD, ARM = dm$ARM, TRT01P = dm$ARM,
    TRT01PN = ifelse(dm$ARMCD == "PBO", 0L, 1L),
    TRT01A = NA_character_, TRT01AN = NA_integer_,
    RANDDT = rand_date, DTHFL = dm$DTHFL, DTHDT = death_date,
    COMPLPCT = pct, ITTFL = "Y", PPFL = ifelse(pct >= 80, "Y", "N"),
    SAFFL = NA_character_,
    MENOSTAT = meno$RPSTRESC, MENOSTN = as.integer(meno$RPORRES),
    TNMSTAGE = stage$RSSTRESC, TNMSTGN = as.integer(stage$RSORRES),
    CHEMOGRP = chemo_group, CHEMOGRN = chemo_code,
    CAPDOSE = dose, CAPDOSU = "mg/day",
    CAPGR1 = ifelse(dose <= 3000, "<=3000", ">3000"),
    CAPGR1N = ifelse(dose <= 3000, 0L, 1L),
    stringsAsFactors = FALSE
  )

  check(nrow(adsl) == 234L && !anyDuplicated(adsl$USUBJID) &&
          sum(adsl$ITTFL == "Y") == 234L && sum(adsl$PPFL == "Y") == 230L &&
          sum(adsl$PPFL == "N") == 4L &&
          identical(as.integer(table(adsl$TRT01PN)), c(117L, 117L)) &&
          identical(as.integer(table(adsl$TRT01PN[adsl$PPFL == "Y"])), c(115L, 115L)),
        "population or treatment counts disagree with the published trial")

  check(dir.exists(dirname(output)), paste("missing", dirname(output), "directory"))
  tmp <- tempfile(pattern = "adsl_", tmpdir = dirname(output), fileext = ".csv")
  on.exit(unlink(tmp), add = TRUE)
  write.csv(adsl, tmp, row.names = FALSE, na = "")

  if (file.exists(output)) {
    if (identical(readLines(output, warn = FALSE), readLines(tmp, warn = FALSE))) {
      message("ADSL unchanged; existing file retained.")
      return(invisible(adsl))
    }
    # Always back up changed output; no overwrite option needed.
    stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
    backup <- file.path(dirname(output), paste0("adsl_backup_", stamp, ".csv"))
    suffix <- 1L
    while (file.exists(backup)) {
      backup <- file.path(dirname(output), paste0("adsl_backup_", stamp, "_", suffix, ".csv"))
      suffix <- suffix + 1L
    }
    check(file.copy(output, backup), "could not back up existing adsl.csv; no changes made")
    message("Previous ADSL backed up: ", backup)
  }
  check(file.copy(tmp, output, overwrite = TRUE), "could not write data/adam/adsl.csv")
  message("ADSL built: 234 participants; ITT 234; reconstructed PP 230; 33 columns.")
  invisible(adsl)
}

build_glorious_adsl()
