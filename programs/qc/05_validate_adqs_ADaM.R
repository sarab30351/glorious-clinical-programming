# GLORIOUS | Day 5: Independent ADQS source-to-analysis QC

check_glorious_adqs <- function() {
  need <- function(ok, msg) {
    if (!isTRUE(ok)) stop("ADQS QC FAILED: ", msg, call. = FALSE)
  }
  read_csv <- function(path, required) {
    need(file.exists(path), paste("missing", path))
    z <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    need(all(required %in% names(z)),
         paste("missing columns in", path,
               paste(setdiff(required, names(z)), collapse = ", ")))
    z
  }
  as_score <- function(z, name) {
    z <- trimws(as.character(z))
    z[is.na(z) | toupper(z) %in% c("", "NA")] <- NA_character_
    v <- suppressWarnings(as.numeric(z))
    need(all(is.na(z) | (!is.na(v) & is.finite(v))),
         paste("invalid numeric source:", name))
    v
  }
  same_num <- function(actual, expected) {
    n <- suppressWarnings(as.numeric(actual))
    length(n) == length(expected) &&
      !any(!is.na(actual) & is.na(n)) &&
      identical(is.na(n), is.na(expected)) &&
      all(n[!is.na(n)] == expected[!is.na(expected)])
  }
  same_char <- function(actual, expected) {
    identical(as.character(actual), as.character(expected))
  }

  adsl_cols <- c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P",
                 "TRT01PN", "HRSTAT", "HRSTATN", "ITTFL", "PPFL")
  adqs_cols <- c(adsl_cols, "ASEQ", "PARAMCD", "PARAM", "PARAMN",
                 "AVISITN", "AVISIT", "AVAL", "BASE", "CHG", "ABLFL",
                 "ANL01FL", "MISSINGFL", "SCORETYP", "SRCFILE",
                 "SRCVAR", "SRCMAPID", "QSSEQ")
  x <- read_csv("data/adam/adqs.csv", adqs_cols)
  a <- read_csv("data/adam/adsl.csv", adsl_cols)
  q <- read_csv("data/sdtm/qs.csv",
                c("USUBJID", "QSSEQ", "QSSPID", "QSTESTCD", "QSSTRESN",
                  "QSSTAT", "QSBLFL", "VISIT"))
  need(nrow(a) == 234L && !anyDuplicated(a$USUBJID) &&
             nrow(x) == 2106L && length(unique(x$USUBJID)) == 234L &&
             !anyDuplicated(x[c("USUBJID", "PARAMCD", "AVISITN")]) &&
             setequal(x$USUBJID, a$USUBJID),
       "ADQS must have nine unique parameter/visit records per ADSL participant")
  need(nrow(q) == 702L && !anyDuplicated(q[c("USUBJID", "VISIT")]) &&
             setequal(q$USUBJID, a$USUBJID) &&
             all(q$QSTESTCD == "HFQOL101"),
       "HF-QoL QS record coverage or test code mismatch")
  need(all(table(x$PARAMCD, x$AVISITN) == 234L) &&
             identical(sort(unique(x$PARAMCD)), c("BR23TOT", "C30TOT", "HFQOL")) &&
             identical(sort(unique(x$AVISITN)), c("1", "2", "3")),
       "unexpected parameter/visit coverage")
  need(all(a$ITTFL == "Y" & a$TRT01PN %in% c("0", "1")),
       "unexpected ADSL analysis population or treatment")

  paths <- c("data/Anonymised_data.xlsx", "data/raw/Anonymised_data.xlsx",
             "Anonymised_data.xlsx")
  found <- paths[file.exists(paths)]
  need(length(found) > 0L, "Anonymised_data.xlsx not found")
  need(requireNamespace("readxl", quietly = TRUE),
       "install readxl once: install.packages('readxl')")
  raw <- as.data.frame(readxl::read_excel(found[1], sheet = "Sheet1",
                                           col_types = "text"),
                       stringsAsFactors = FALSE)
  need(nrow(raw) == 234L && "ID" %in% names(raw),
       "source workbook must contain 234 rows and ID")
  ids <- suppressWarnings(as.numeric(raw$ID))
  need(!anyNA(ids) && !anyDuplicated(ids) && all(ids == floor(ids) & ids >= 1),
       "source workbook IDs invalid")
  key <- paste0("GLORIOUS-", as.integer(ids))
  need(setequal(key, a$USUBJID), "workbook participant set differs from ADSL")
  raw <- raw[match(a$USUBJID, key), , drop = FALSE]

  visits <- c("BASELINE", "END OF CYCLE 4", "END OF TREATMENT")
  params <- c("HFQOL", "C30TOT", "BR23TOT")
  labels <- c("HF-QoL released daily activity total",
             "QLQ-C30 source-reported total (unverified)",
             "QLQ-BR23 source-reported total (unverified)")
  src <- rbind(
    c("HF_QoL_at_baseline", "HF_QoL_at_the_end_of_cycle_4_of_capecitabine_treatment",
      "HF_QoL_at_the_end_of_capecitabine_treatment"),
    c("QLQ_C30_at_baseline", "QLQ_C30_at_the_end_of_cycle_4_of_capecitabine_treatment",
      "QLQ_C30_at_the_end_of_capecitabine_treatment"),
    c("QLQ_BR23_at_baseline", "QLQ_BR23_at_the_end_of_cycle_4_of_capecitabine_treatment",
      "QLQ_BR23_at_the_end_of_capecitabine_treatment")
  )
  map <- rbind(c("M33", "M36", "M39"), c("M34", "M37", "M40"),
               c("M35", "M38", "M41"))
  need(all(as.vector(src) %in% names(raw)), "workbook missing questionnaire source variables")
  q <- q[order(match(q$USUBJID, a$USUBJID), match(q$VISIT, visits)), ]
  need(identical(q$USUBJID, rep(a$USUBJID, each = 3L)) &&
             identical(q$VISIT, rep(visits, times = 234L)) &&
             identical(q$QSSPID, rep(map[1, ], times = 234L)),
       "QS subject/visit/source mapping does not align with ADSL")
  qnum <- as_score(q$QSSTRESN, "QSSTRESN")
  need(all(ifelse(is.na(qnum), q$QSSTAT == "NOT DONE", is.na(q$QSSTAT))),
       "QS completion status disagrees with its score")
  need(all((!is.na(q$QSBLFL) & q$QSBLFL == "Y") ==
             (q$VISIT == "BASELINE" & !is.na(qnum))),
       "QS baseline flag inconsistent with observed baseline score")

  for (k in 1:3) {
    baseline <- as_score(raw[[src[k, 1L]]], src[k, 1L])
    need(sum(is.na(baseline)) == 4L,
         paste("unexpected baseline missingness for", params[k]))
    for (j in 1:3) {
      part <- x[x$PARAMCD == params[k] & x$AVISITN == as.character(j), ]
      part <- part[match(a$USUBJID, part$USUBJID), , drop = FALSE]
      label <- paste(params[k], visits[j])
      need(nrow(part) == 234L && same_char(part$USUBJID, a$USUBJID),
           paste(label, "participant coverage mismatch"))
      for (field in setdiff(adsl_cols, "USUBJID")) {
        need(same_char(part[[field]], a[[field]]),
             paste(label, "ADSL mismatch:", field))
      }
      value <- as_score(raw[[src[k, j]]], src[k, j])
      need(sum(is.na(value)) == 4L,
           paste(label, "missing score count mismatch"))
      if (k == 1L) {
        qi <- q[seq(j, 702L, by = 3L), ]
        need(same_num(qi$QSSTRESN, value),
             paste(label, "QS differs from original workbook"))
        need(same_char(part$QSSEQ, qi$QSSEQ),
             paste(label, "QSSEQ traceability mismatch"))
      } else {
        need(all(is.na(part$QSSEQ)),
             paste(label, "must not invent QS records for held EORTC totals"))
      }
      change <- if (j == 1L) rep(NA_real_, 234L) else value - baseline
      want_abl <- ifelse(j == 1L & !is.na(value), "Y", NA_character_)
      want_anl <- ifelse(k == 1L & j > 1L & !is.na(value) &
                           !is.na(baseline), "Y", NA_character_)
      want_missing <- ifelse(is.na(value), "Y", NA_character_)
      want_type <- if (k == 1L) "RELEASED HF-QOL TOTAL (LOCAL)" else
        "SOURCE-REPORTED EORTC TOTAL (UNVERIFIED)"
      want_file <- if (k == 1L) "qs.csv" else "Anonymised_data.xlsx"
      want_field <- if (k == 1L) "QSSTRESN" else src[k, j]
      need(same_num(part$AVAL, value) && same_num(part$BASE, baseline) &&
               same_num(part$CHG, change),
           paste(label, "AVAL/BASE/CHG mismatch"))
      need(same_char(part$ABLFL, want_abl) &&
               same_char(part$ANL01FL, want_anl) &&
               same_char(part$MISSINGFL, want_missing),
           paste(label, "analysis or missingness flag mismatch"))
      need(all(part$ASEQ == as.character((k - 1L) * 3L + j) &
                 part$PARAMN == as.character(k) &
                 part$AVISIT == visits[j] &
                 part$PARAM == labels[k] &
                 part$SCORETYP == want_type &
                 part$SRCFILE == want_file &
                 part$SRCVAR == want_field &
                 part$SRCMAPID == map[k, j]),
           paste(label, "parameter, visit, or source metadata mismatch"))
    }
  }
  need(sum(is.na(x$AVAL)) == 36L &&
             sum(x$ANL01FL == "Y", na.rm = TRUE) == 460L &&
             all(table(x$PARAMCD, x$TRT01PN) == 351L),
       "overall missingness, model eligibility, or treatment counts disagree")
  message("ADQS Day 5 QC PASSED: 234 participants; 2,106 records; ",
          "3 parameters; 36 missing; HF-QoL model records=460. ",
          "EORTC total-score definitions remain unresolved.")
  invisible(TRUE)
}

check_glorious_adqs()
