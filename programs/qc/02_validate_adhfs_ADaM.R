# GLORIOUS | Day 2: independent checks of the exported ADHFS CSV

check_glorious_adhfs <- function() {
  need <- function(ok, msg) {
    if (!isTRUE(ok)) stop("ADHFS QC FAILED: ", msg, call. = FALSE)
  }
  read_txt <- function(path, required) {
    need(file.exists(path), paste("missing", path))
    d <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    need(all(required %in% names(d)), paste("missing required columns in", path))
    d
  }
  a <- read_txt("data/adam/adsl.csv",
                c("STUDYID", "USUBJID", "TRT01P", "TRT01PN", "SITEID",
                  "HRSTAT", "HRSTATN", "ITTFL", "PPFL"))
  f <- read_txt("data/sdtm/fa.csv",
                c("STUDYID", "USUBJID", "FASEQ", "FASPID", "FAACPTFL",
                  "FAOBJ", "FATESTCD", "FASCAT", "FACOLSRT", "FAORRES"))
  d <- read_txt("data/adam/adhfs.csv",
                c("STUDYID", "USUBJID", "ASEQ", "PARAMCD", "PARAMN",
                  "AVAL", "AVALC", "ANL01FL", "SRCDOM", "SRCVAR", "SRCSEQ",
                  "ITTFL", "PPFL", "TRT01PN", "TRT01P", "SITEID",
                  "HRSTAT", "HRSTATN"))

  need(nrow(a) == 234L && !anyDuplicated(a$USUBJID), "invalid ADSL roster")
  need(nrow(d) == 468L, "ADHFS must have 2 records for 234 subjects")
  need(!anyNA(d$USUBJID) && !anyNA(d$PARAMCD) &&
         !anyDuplicated(paste(d$USUBJID, d$PARAMCD)),
       "duplicate or missing ADHFS subject/parameter key")
  need(setequal(d$USUBJID, a$USUBJID), "ADHFS does not cover ADSL participants")
  need(setequal(d$PARAMCD, c("HFS2PLUS", "HFSFINAL")), "unexpected parameters")
  need(all(table(d$PARAMCD) == 234L), "each parameter needs 234 records")

  # Use the original (not standardized) source result, in independent logic.
  q <- f[!is.na(f$FASPID) & f$FASPID == "M15" &
           !is.na(f$FAACPTFL) & f$FAACPTFL == "Y", , drop = FALSE]
  need(nrow(q) == 234L && !anyDuplicated(q$USUBJID) &&
         setequal(q$USUBJID, a$USUBJID), "accepted final FA records incomplete")
  need(all(q$FAOBJ == "HAND-FOOT SYNDROME" & q$FATESTCD == "TOXGR" &
             q$FASCAT == "RELEASED SUMMARY" & q$FACOLSRT == "MAXIMUM"),
       "accepted FA records have unexpected metadata")
  need(all(is.na(q$FAORRES) | q$FAORRES %in% c("0", "1", "2", "3")),
       "invalid original FA grade")

  # Compare each participant without relying on row order.
  p <- d[d$PARAMCD == "HFS2PLUS", , drop = FALSE]
  g <- d[d$PARAMCD == "HFSFINAL", , drop = FALSE]
  p <- p[match(a$USUBJID, p$USUBJID), , drop = FALSE]
  g <- g[match(a$USUBJID, g$USUBJID), , drop = FALSE]
  q <- q[match(a$USUBJID, q$USUBJID), , drop = FALSE]
  source_grade <- as.integer(q$FAORRES)
  should_event <- ifelse(is.na(source_grade), NA_integer_,
                         as.integer(source_grade %in% c(2L, 3L)))
  same <- function(x, y) all((is.na(x) & is.na(y)) |
                               (!is.na(x) & !is.na(y) & x == y))
  need(same(as.integer(p$AVAL), should_event), "HFS2PLUS values differ from original FA grades")
  need(same(as.integer(g$AVAL), source_grade), "HFSFINAL values differ from original FA grades")
  need(same(p$AVALC, ifelse(is.na(should_event), NA_character_,
                           ifelse(should_event == 1L, "Y", "N"))),
       "primary character analysis results inconsistent")
  need(same(g$AVALC, ifelse(is.na(source_grade), NA_character_,
                           as.character(source_grade))),
       "graded character analysis results inconsistent")
  need(all(p$ASEQ == "1" & p$PARAMN == "1" &
             g$ASEQ == "2" & g$PARAMN == "2"), "invalid parameter numbering")
  need(same(p$ANL01FL, ifelse(!is.na(should_event) & a$ITTFL == "Y", "Y", NA_character_)) &&
         all(is.na(g$ANL01FL)), "invalid primary-analysis flags")

  for (v in c("STUDYID", "TRT01P", "TRT01PN", "SITEID", "HRSTAT",
              "HRSTATN", "ITTFL", "PPFL")) {
    need(same(p[[v]], a[[v]]) && same(g[[v]], a[[v]]),
         paste("ADSL variable disagrees:", v))
  }
  need(all(p$SRCDOM == "FA" & g$SRCDOM == "FA" &
             p$SRCVAR == "FASTRESN" & g$SRCVAR == "FASTRESN") &&
         same(p$SRCSEQ, q$FASEQ) && same(g$SRCSEQ, q$FASEQ),
       "missing or invalid SDTM source traceability")
  need(sum(p$AVAL == "1", na.rm = TRUE) == 51L &&
         sum(p$AVAL[a$TRT01PN == "1"] == "1", na.rm = TRUE) == 17L &&
         sum(p$AVAL[a$TRT01PN == "0"] == "1", na.rm = TRUE) == 34L,
       "published primary endpoint event counts do not match")
  need(identical(as.integer(table(factor(source_grade, levels = 0:3))),
                 c(107L, 76L, 43L, 8L)), "unexpected final grade distribution")
  need(sum(is.na(p$AVAL)) == 0L, "missing outcomes differ from this public release")
  message("ADHFS Day 2 QC PASSED: 234 subjects, 468 records, 0 missing endpoints; MEC=17, PBO=34.")
  invisible(TRUE)
}

check_glorious_adhfs()
