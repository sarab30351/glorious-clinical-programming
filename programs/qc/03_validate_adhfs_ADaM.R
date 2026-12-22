# GLORIOUS | ADHFS Day 3 independent QC

check_glorious_adhfs <- function() {
  need <- function(ok, why) {
    if (!isTRUE(ok)) stop("ADHFS QC FAILED: ", why, call. = FALSE)
  }
  read_txt <- function(path, cols) {
    need(file.exists(path), paste("missing", path))
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  stringsAsFactors = FALSE, check.names = FALSE)
    need(all(cols %in% names(x)), paste("missing columns in", path,
                                      paste(setdiff(cols, names(x)), collapse = ", ")))
    x
  }
  same <- function(x, y) {
    length(x) == length(y) && all((is.na(x) & is.na(y)) |
                                    (!is.na(x) & !is.na(y) & x == y))
  }
  a <- read_txt("data/adam/adsl.csv", c("STUDYID", "USUBJID", "SUBJID",
                "SITEID", "TRT01P", "TRT01PN", "HRSTAT", "HRSTATN",
                "ITTFL", "PPFL"))
  f <- read_txt("data/sdtm/fa.csv", c("STUDYID", "USUBJID", "FASEQ", "FASPID",
                "FATESTCD", "FAOBJ", "FASCAT", "FAORRES", "FASTRESC",
                "FASTRESN", "FASTRESU", "FAACPTFL", "FACOLSRT", "VISITNUM"))
  # ADHFS carries only the ten selected subject-level columns, not all ADSL columns.
  d <- read_txt("data/adam/adhfs.csv", c(
    "STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P", "TRT01PN",
    "HRSTAT", "HRSTATN", "ITTFL", "PPFL", "ASEQ", "PARAMCD", "PARAM",
    "PARAMN", "AVAL", "AVALC", "ANL01FL", "SRCDOM", "SRCVAR",
    "SRCSEQ", "CYCLE", "AVALU"))
  need(nrow(a) == 234L && !anyNA(a$USUBJID) &&
         !anyDuplicated(a$USUBJID) && all(a$ITTFL == "Y"), "bad ADSL roster")
  need(nrow(d) == 3327L && !anyNA(d$USUBJID) && !anyNA(d$PARAMCD) &&
         !anyDuplicated(paste(d$USUBJID, d$PARAMCD)),
       "expected 3327 uniquely keyed ADHFS records")
  codes <- c("HFS2PLUS", "HFSFINAL", paste0("HFSCYC", 1:8),
             "HFS2ONLY", "HFS3ONLY", "HFSMOD", "NHFSMOD", "HFSONSET")
  need(setequal(d$PARAMCD, codes) && length(unique(d$PARAMCD)) == 15L,
       "unexpected ADHFS parameter codes")
  counts <- table(d$PARAMCD)
  need(all(counts[setdiff(codes, "HFSONSET")] == 234L) &&
         counts[["HFSONSET"]] == 51L, "wrong parameter counts")
  need(setequal(d$USUBJID, a$USUBJID) &&
         all(d$STUDYID == "GLORIOUS"), "missing/unexpected subjects or study")

  # Independent source selection: compare original FAORRES directly with ADHFS.
  # No intermediate derived dataset or build helper is used.
  original <- function(id, count) {
    q <- f[!is.na(f$FASPID) & f$FASPID == id, , drop = FALSE]
    need(nrow(q) == count && !anyNA(q$USUBJID) &&
           !anyDuplicated(q$USUBJID) && all(q$USUBJID %in% a$USUBJID),
         paste("FA", id, "source records missing or duplicated"))
    if (count == 234L) need(setequal(q$USUBJID, a$USUBJID),
                            paste("FA", id, "subject roster mismatch"))
    need(all(q$STUDYID == "GLORIOUS" & !is.na(q$FASEQ) &
               grepl("^[0-9]+$", q$FASEQ)), paste("FA", id, "source ID invalid"))
    q
  }
  final <- original("M15", 234L)
  need(all(final$FATESTCD == "TOXGR" &
             final$FAOBJ == "HAND-FOOT SYNDROME" &
             final$FASCAT == "RELEASED SUMMARY" &
             final$FACOLSRT == "MAXIMUM" & final$FAACPTFL == "Y"),
       "final record is not the adjudicated accepted grade")
  need(all(!is.na(final$FAORRES) & final$FAORRES %in% as.character(0:3)) &&
         all(final$FAORRES == final$FASTRESN), "final original/standard grades invalid")
  grade <- setNames(as.integer(final$FAORRES), final$USUBJID)
  need(identical(as.integer(table(factor(grade, levels = 0:3))),
                 c(107L, 76L, 43L, 8L)), "unexpected final-grade distribution")

  # Check every parameter, participant, origin, value, numeric coding and label.
  audit <- function(code, number, q, expected, label_value,
                    srcvar = "FASTRESN", cycle = NA_character_,
                    unit = NA_character_, primary = FALSE) {
    p <- d[d$PARAMCD == code, , drop = FALSE]
    need(nrow(p) == length(expected) && setequal(p$USUBJID, q$USUBJID),
         paste(code, "subject coverage"))
    q <- q[match(p$USUBJID, q$USUBJID), , drop = FALSE]
    need(same(p$AVAL, as.character(expected)) &&
           same(p$AVALC, as.character(label_value)),
         paste(code, "analysis value disagrees with original FAORRES"))
    need(all(p$PARAMN == as.character(number) &
               p$ASEQ == as.character(number) & p$SRCDOM == "FA" &
               p$SRCVAR == srcvar) && same(p$SRCSEQ, q$FASEQ) &&
           same(p$CYCLE, rep(cycle, nrow(p))) &&
           same(p$AVALU, rep(unit, nrow(p))),
         paste(code, "parameter coding or source traceability"))
    for (v in c("STUDYID", "SUBJID", "SITEID", "TRT01P", "TRT01PN",
                "HRSTAT", "HRSTATN", "ITTFL", "PPFL")) {
      need(same(p[[v]], a[[v]][match(p$USUBJID, a$USUBJID)]),
           paste(code, "ADSL covariate mismatch:", v))
    }
    flagged <- if (primary) ifelse(!is.na(expected), "Y", NA_character_) else
      rep(NA_character_, length(expected))
    need(same(p$ANL01FL, flagged), paste(code, "primary analysis flags"))
    invisible(TRUE)
  }
  yes_no <- function(x) ifelse(is.na(x), NA_character_, ifelse(x == 1L, "Y", "N"))
  g <- grade[a$USUBJID]
  evt <- as.integer(g >= 2L)
  final <- final[match(a$USUBJID, final$USUBJID), , drop = FALSE]
  audit("HFS2PLUS", 1L, final, evt, yes_no(evt), primary = TRUE)
  audit("HFSFINAL", 2L, final, g, as.character(g))

  for (cy in 1:8) {
    q <- original(paste0("M", 15L + cy), 234L)
    need(all(q$FATESTCD == "TOXGR" & q$FAOBJ == "HAND-FOOT SYNDROME" &
               q$FASCAT == "CYCLE SUMMARY" & q$FACOLSRT == "MAXIMUM" &
               q$VISITNUM == as.character(cy) & is.na(q$FAACPTFL)),
         paste("cycle", cy, "FA source metadata"))
    need(all(!is.na(q$FAORRES) & q$FAORRES %in% as.character(0:3)) &&
           all(q$FAORRES == q$FASTRESN),
         paste("cycle", cy, "source grade mismatch"))
    q <- q[match(a$USUBJID, q$USUBJID), , drop = FALSE]
    audit(paste0("HFSCYC", cy), cy + 2L, q, as.integer(q$FAORRES),
          q$FAORRES, cycle = as.character(cy))
  }
  for (z in 2:3) {
    flag <- as.integer(g == z)
    audit(paste0("HFS", z, "ONLY"), 9L + z, final, flag, yes_no(flag))
  }

  for (i in 1:2) {
    q <- original(paste0("M", 23L + i), 234L)
    category <- if (i == 1L) "HFS-RELATED" else "NON-HFS-RELATED"
    code <- if (i == 1L) "HFSMOD" else "NHFSMOD"
    labels <- c("NA" = "NO MODIFICATION", "25" = "25% DOSE REDUCTION",
                "50" = "50% DOSE REDUCTION", "100" = "DISCONTINUED")
    need(all(q$FATESTCD == "CAPMOD" & q$FAOBJ == "CAPECITABINE" &
               q$FASCAT == category) &&
           all(!is.na(q$FAORRES) & q$FAORRES %in% names(labels)) &&
           all(q$FASTRESC == unname(labels[q$FAORRES])) &&
           all(is.na(q$FASTRESN)), paste(code, "original modification values"))
    q <- q[match(a$USUBJID, q$USUBJID), , drop = FALSE]
    value <- as.integer(ifelse(q$FAORRES == "NA", "0", q$FAORRES))
    audit(code, 12L + i, q, value, q$FASTRESC, "FAORRES", unit = "PERCENT")
    if (i == 1L) {
      need(sum(value > 0L) == 25L &&
             sum(value[a$TRT01PN == "1"] > 0L) == 9L &&
             sum(value[a$TRT01PN == "0"] > 0L) == 16L,
           "HFS-related dose-modification counts")
    } else {
      need(sum(value > 0L) == 6L &&
             sum(value[a$TRT01PN == "1"] > 0L) == 3L &&
             sum(value[a$TRT01PN == "0"] > 0L) == 3L,
           "non-HFS dose-modification counts")
    }
  }

  q <- original("M26", 51L)
  need(all(q$FATESTCD == "HFS2TIME" & q$FAOBJ == "GRADE 2 OR 3 HFS" &
             is.na(q$FASCAT) & q$FASTRESU == "DAYS" &
             !is.na(q$FAORRES) & grepl("^[0-9]+$", q$FAORRES) &
             as.integer(q$FAORRES) > 0L & q$FAORRES == q$FASTRESN),
       "invalid event-only HFS onset data")
  need(setequal(q$USUBJID, names(grade)[grade >= 2L]),
       "onset subjects do not match final-grade cases")
  q <- q[match(a$USUBJID[a$USUBJID %in% q$USUBJID], q$USUBJID), , drop = FALSE]
  audit("HFSONSET", 15L, q, as.integer(q$FAORRES), q$FAORRES, unit = "DAYS")
  need(sum(evt[a$TRT01PN == "1"] == 1L) == 17L &&
         sum(evt[a$TRT01PN == "0"] == 1L) == 34L,
       "Day 2 primary result has changed")
  need(sum(g[a$TRT01PN == "1"] == 2L) == 14L &&
         sum(g[a$TRT01PN == "0"] == 2L) == 29L &&
         sum(g[a$TRT01PN == "1"] == 3L) == 3L &&
         sum(g[a$TRT01PN == "0"] == 3L) == 5L,
       "grade 2/3 treatment breakdown mismatch")
  message("ADHFS Day 3 QC PASSED: 234 subjects; 3327 records; 15 parameters; ",
          "primary events MEC=17, PBO=34; grade 2/3, cycles, modifications and onset checked.")
  invisible(TRUE)
}

check_glorious_adhfs()
