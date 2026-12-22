# GLORIOUS | ADHFS Days 2-3: primary and secondary HFS parameters

build_glorious_adhfs <- function() {
  need <- function(ok, why) {
    if (!isTRUE(ok)) stop("ADHFS build: ", why, call. = FALSE)
  }
  read_txt <- function(path, cols) {
    need(file.exists(path), paste("missing", path, "(check getwd())"))
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    need(all(cols %in% names(x)), paste("columns missing in", path,
                                      paste(setdiff(cols, names(x)), collapse = ", ")))
    x
  }
  a <- read_txt("data/adam/adsl.csv",
                c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P",
                  "TRT01PN", "HRSTAT", "HRSTATN", "ITTFL", "PPFL"))
  f <- read_txt("data/sdtm/fa.csv",
                c("STUDYID", "USUBJID", "FASEQ", "FASPID", "FATESTCD",
                  "FAOBJ", "FASCAT", "FAORRES", "FASTRESC", "FASTRESN",
                  "FASTRESU", "FAACPTFL", "FACOLSRT", "VISITNUM"))
  need(nrow(a) == 234L && !anyNA(a$USUBJID) && !anyDuplicated(a$USUBJID),
       "ADSL must contain 234 distinct participants")
  need(all(a$STUDYID == "GLORIOUS") && all(a$ITTFL == "Y") &&
         all(a$TRT01PN %in% c("0", "1")) &&
         all(a$PPFL %in% c("Y", "N")), "unexpected ADSL study/population/treatment")
  need(all(!is.na(a$SITEID) & nzchar(a$SITEID) &
             !is.na(a$HRSTAT) & nzchar(a$HRSTAT)), "ADSL adjustment variables missing")

  # Each requested SDTM finding has at most one record per person. Selection
  # is by the original mapping ID, not by row order or broad text matching.
  take <- function(id, test, object, category, count = 234L) {
    q <- f[which(!is.na(f$FASPID) & f$FASPID == id), , drop = FALSE]
    need(nrow(q) == count && !anyNA(q$USUBJID) &&
           !anyDuplicated(q$USUBJID) && all(q$USUBJID %in% a$USUBJID),
         paste(id, "has unexpected coverage or duplicate subjects"))
    if (count == nrow(a)) need(setequal(q$USUBJID, a$USUBJID),
                               paste(id, "does not cover ADSL"))
    category_ok <- if (nzchar(category)) {
      !is.na(q$FASCAT) & q$FASCAT == category
    } else {
      is.na(q$FASCAT)
    }
    need(all(q$STUDYID == "GLORIOUS" & q$FATESTCD == test &
               q$FAOBJ == object & category_ok),
         paste(id, "source metadata mismatch"))
    need(all(!is.na(q$FASEQ) & grepl("^[0-9]+$", q$FASEQ)),
         paste(id, "invalid FA sequence"))
    q[match(a$USUBJID[a$USUBJID %in% q$USUBJID], q$USUBJID), , drop = FALSE]
  }
  grade_check <- function(q, id) {
    need(all(is.na(q$FASTRESN) | q$FASTRESN %in% as.character(0:3)) &&
           all((is.na(q$FASTRESN) & is.na(q$FAORRES)) |
                 (!is.na(q$FASTRESN) & !is.na(q$FAORRES) &
                    q$FASTRESN == q$FAORRES)),
         paste(id, "has invalid or discordant original/standard grades"))
    as.integer(q$FASTRESN)
  }
  final <- take("M15", "TOXGR", "HAND-FOOT SYNDROME", "RELEASED SUMMARY")
  need(all(final$FAACPTFL == "Y" & final$FACOLSRT == "MAXIMUM"),
       "M15 must be the accepted maximum adjudicated grade")
  g <- grade_check(final, "M15")
  event <- ifelse(is.na(g), NA_integer_, as.integer(g >= 2L))
  need(sum(event == 1L, na.rm = TRUE) == 51L &&
         sum(event[a$TRT01PN == "1"] == 1L, na.rm = TRUE) == 17L &&
         sum(event[a$TRT01PN == "0"] == 1L, na.rm = TRUE) == 34L,
       "primary HFS event counts disagree with this release")

  base <- a[, c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P",
                "TRT01PN", "HRSTAT", "HRSTATN", "ITTFL", "PPFL")]
  base$TRT01PN <- as.integer(base$TRT01PN)
  base$HRSTATN <- as.integer(base$HRSTATN)
  make_param <- function(q, id, label, number, value, value_char,
                         src_var = "FASTRESN", cycle = NA_integer_,
                         unit = NA_character_, primary = FALSE) {
    x <- base[base$USUBJID %in% q$USUBJID, , drop = FALSE]
    q <- q[match(x$USUBJID, q$USUBJID), , drop = FALSE]
    x$ASEQ <- as.integer(number)
    x$PARAMCD <- id
    x$PARAM <- label
    x$PARAMN <- as.integer(number)
    x$AVAL <- as.integer(value)
    x$AVALC <- as.character(value_char)
    x$ANL01FL <- if (primary) ifelse(x$ITTFL == "Y" & !is.na(x$AVAL),
                                     "Y", NA_character_) else NA_character_
    x$SRCDOM <- "FA"
    x$SRCVAR <- src_var
    x$SRCSEQ <- as.integer(q$FASEQ)
    x$CYCLE <- as.integer(cycle)
    x$AVALU <- unit
    x
  }
  yes_no <- function(z) ifelse(is.na(z), NA_character_, ifelse(z == 1L, "Y", "N"))
  rows <- list(
    make_param(final, "HFS2PLUS", "Grade >=2 Hand-Foot Syndrome", 1L,
               event, yes_no(event), primary = TRUE),
    make_param(final, "HFSFINAL", "Final Adjudicated Hand-Foot Syndrome Grade", 2L,
               g, ifelse(is.na(g), NA_character_, as.character(g)))
  )

  # The 8 cycle-coded values are retained as LIMITED SOURCE DESCRIPTIONS.
  # Zero is not proof of assessment; no valid observed-cycle denominator exists.
  for (cy in 1:8) {
    id <- paste0("M", 15L + cy)
    q <- take(id, "TOXGR", "HAND-FOOT SYNDROME", "CYCLE SUMMARY")
    need(all(q$FACOLSRT == "MAXIMUM" & q$VISITNUM == as.character(cy) &
               is.na(q$FAACPTFL)), paste(id, "cycle metadata mismatch"))
    v <- grade_check(q, id)
    rows[[length(rows) + 1L]] <- make_param(
      q, paste0("HFSCYC", cy), paste0("Source HFS Grade, Cycle ", cy), cy + 2L,
      v, ifelse(is.na(v), NA_character_, as.character(v)), cycle = cy)
  }
  for (exact_grade in 2:3) {
    z <- ifelse(is.na(g), NA_integer_, as.integer(g == exact_grade))
    rows[[length(rows) + 1L]] <- make_param(
      final, paste0("HFS", exact_grade, "ONLY"),
      paste0("Final HFS Grade Exactly ", exact_grade), 9L + exact_grade,
      z, yes_no(z))
  }

  # For FA M24/M25, literal FAORRES="NA" means NO MODIFICATION (0%).
  # It is NOT a missing result. No event date or precise modification timing.
  for (i in 1:2) {
    id <- if (i == 1L) "M24" else "M25"
    cat <- if (i == 1L) "HFS-RELATED" else "NON-HFS-RELATED"
    code <- if (i == 1L) "HFSMOD" else "NHFSMOD"
    q <- take(id, "CAPMOD", "CAPECITABINE", cat)
    allowed <- c("NA" = "NO MODIFICATION", "25" = "25% DOSE REDUCTION",
                 "50" = "50% DOSE REDUCTION", "100" = "DISCONTINUED")
    need(all(!is.na(q$FAORRES) & q$FAORRES %in% names(allowed)) &&
           all(q$FASTRESC == unname(allowed[q$FAORRES])) &&
           all(is.na(q$FASTRESN)), paste(id, "invalid capecitabine modification coding"))
    v <- as.integer(ifelse(q$FAORRES == "NA", "0", q$FAORRES))
    rows[[length(rows) + 1L]] <- make_param(
      q, code, paste0(cat, " Capecitabine Modification"), 12L + i,
      v, q$FASTRESC, src_var = "FAORRES", unit = "PERCENT")
  }

  # Event times exist for cases only; do NOT invent censoring for noncases.
  onset <- take("M26", "HFS2TIME", "GRADE 2 OR 3 HFS", "", count = 51L)
  need(setequal(onset$USUBJID, a$USUBJID[event == 1L]) &&
         all(onset$FASTRESU == "DAYS" & onset$FAORRES == onset$FASTRESN &
               !is.na(onset$FASTRESN) & grepl("^[0-9]+$", onset$FASTRESN) &
               as.integer(onset$FASTRESN) > 0L),
       "onset dates/times missing or not restricted to HFS events")
  days <- as.integer(onset$FASTRESN)
  rows[[length(rows) + 1L]] <- make_param(
    onset, "HFSONSET", "Initiation Day of Grade >=2 HFS Among Cases", 15L,
    days, as.character(days), unit = "DAYS")

  d <- do.call(rbind, rows)
  d <- d[order(match(d$USUBJID, a$USUBJID), d$PARAMN), , drop = FALSE]
  rownames(d) <- NULL
  need(nrow(d) == 3327L && !anyDuplicated(paste(d$USUBJID, d$PARAMCD)) &&
         length(unique(d$PARAMCD)) == 15L,
       "unexpected ADHFS records, parameters, or duplicate keys")

  out <- "data/adam/adhfs.csv"
  need(dir.exists(dirname(out)), paste("missing output directory", dirname(out)))
  tmp <- tempfile(pattern = "adhfs_", tmpdir = dirname(out), fileext = ".csv")
  on.exit(unlink(tmp), add = TRUE)
  write.csv(d, tmp, row.names = FALSE, na = "")
  if (file.exists(out)) {
    if (identical(readLines(out, warn = FALSE), readLines(tmp, warn = FALSE))) {
      message("ADHFS unchanged; existing file retained.")
      return(invisible(d))
    }
    stamp <- format(Sys.time(), "%Y%m%d_%H%M%S")
    backup <- file.path(dirname(out), paste0("adhfs_backup_", stamp, ".csv"))
    n <- 1L
    while (file.exists(backup)) {
      backup <- file.path(dirname(out), paste0("adhfs_backup_", stamp, "_", n, ".csv"))
      n <- n + 1L
    }
    need(file.copy(out, backup), "failed to back up previous ADHFS")
    message("Previous ADHFS backed up: ", backup)
  }
  need(file.copy(tmp, out, overwrite = TRUE), "failed to write ADHFS")
  message("ADHFS Day 3 built: 3327 rows, 15 parameters; primary events MEC=17, PBO=34.")
  invisible(d)
}

build_glorious_adhfs()
