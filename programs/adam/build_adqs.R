# GLORIOUS | Day 5: Build ADQS (HF-QoL and source-reported QLQ totals)

build_glorious_adqs <- function() {
  need <- function(ok, msg) {
    if (!isTRUE(ok)) stop("ADQS build: ", msg, call. = FALSE)
  }
  read_csv <- function(path, fields) {
    need(file.exists(path), paste("missing", path, "(check getwd())"))
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    need(all(fields %in% names(x)),
         paste("missing columns in", path,
               paste(setdiff(fields, names(x)), collapse = ", ")))
    x
  }
  score <- function(x, label) {
    z <- trimws(as.character(x))
    z[is.na(z) | toupper(z) %in% c("", "NA")] <- NA_character_
    v <- suppressWarnings(as.numeric(z))
    need(all(is.na(z) | (!is.na(v) & is.finite(v))),
         paste(label, "has an unrecognized numeric value"))
    v
  }
  same <- function(x, y) {
    length(x) == length(y) &&
      all((is.na(x) & is.na(y)) | (!is.na(x) & !is.na(y) & x == y))
  }
  save_csv <- function(x, path) {
    dir.create(dirname(path), recursive = TRUE, showWarnings = FALSE)
    tmp <- tempfile("glorious_", tmpdir = dirname(path), fileext = ".csv")
    on.exit(if (file.exists(tmp)) unlink(tmp), add = TRUE)
    write.csv(x, tmp, row.names = FALSE, na = "")
    if (file.exists(path)) {
      if (identical(unname(tools::md5sum(path)), unname(tools::md5sum(tmp)))) {
        message("ADQS unchanged; existing output retained.")
        return(invisible(FALSE))
      }
      backup <- file.path(dirname(path), paste0(
        "adqs_backup_", format(Sys.time(), "%Y%m%d_%H%M%S"), ".csv"))
      need(!file.exists(backup) && file.copy(path, backup),
           "unable to back up existing ADQS")
      message("Backed up previous ADQS to ", backup)
    }
    need(file.copy(tmp, path, overwrite = TRUE), "unable to write ADQS")
    invisible(TRUE)
  }

  fields <- c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P",
              "TRT01PN", "HRSTAT", "HRSTATN", "ITTFL", "PPFL")
  a <- read_csv("data/adam/adsl.csv", fields)
  need(nrow(a) == 234L && !anyNA(a$USUBJID) && !anyDuplicated(a$USUBJID),
       "ADSL must contain 234 unique participants")
  need(all(a$STUDYID == "GLORIOUS" & a$ITTFL == "Y" &
             a$TRT01PN %in% c("0", "1") & a$PPFL %in% c("Y", "N")),
       "unexpected ADSL population or treatment coding")

  visits <- c("BASELINE", "END OF CYCLE 4", "END OF TREATMENT")
  spids <- c("M33", "M36", "M39")
  qfields <- c("USUBJID", "QSSEQ", "QSSPID", "QSTESTCD", "QSTEST",
               "QSCAT", "QSSTRESN", "QSSTAT", "QSBLFL", "VISIT")
  q <- read_csv("data/sdtm/qs.csv", qfields)
  need(nrow(q) == 702L && !anyDuplicated(q[c("USUBJID", "VISIT")]) &&
             all(q$VISIT %in% visits) && setequal(q$USUBJID, a$USUBJID),
       "QS must contain one HF-QoL record per participant and visit")
  need(all(q$QSTESTCD == "HFQOL101" &
             q$QSTEST == "HFQOL1-Daily Activity Total" &
             q$QSCAT == "HF-QOL DAILY ACTIVITY"),
       "unexpected HF-QoL source metadata")
  q <- q[order(match(q$USUBJID, a$USUBJID), match(q$VISIT, visits)), ]
  rownames(q) <- NULL
  need(identical(q$USUBJID, rep(a$USUBJID, each = 3L)) &&
             identical(q$VISIT, rep(visits, times = 234L)) &&
             identical(q$QSSPID, rep(spids, times = 234L)),
       "QS visit coverage or source mapping ID differs from expected")
  qval <- score(q$QSSTRESN, "QS.QSSTRESN")
  need(all(ifelse(is.na(qval), q$QSSTAT == "NOT DONE", is.na(q$QSSTAT))) &&
             sum(is.na(qval)) == 12L,
       "QS missingness / completion status mismatch")
  need(all((!is.na(q$QSBLFL) & q$QSBLFL == "Y") ==
             (q$VISIT == "BASELINE" & !is.na(qval))),
       "QS baseline flag inconsistent with observed baseline score")

  candidates <- c("data/Anonymised_data.xlsx", "data/raw/Anonymised_data.xlsx",
                  "Anonymised_data.xlsx")
  path <- candidates[file.exists(candidates)]
  need(length(path) > 0L,
       "missing Anonymised_data.xlsx; place it in data/ or repository root")
  need(requireNamespace("readxl", quietly = TRUE),
       "install readxl once: install.packages('readxl')")
  raw <- as.data.frame(readxl::read_excel(path[1], sheet = "Sheet1",
                                           col_types = "text"),
                       stringsAsFactors = FALSE)
  source_vars <- rbind(
    c("HF_QoL_at_baseline", "HF_QoL_at_the_end_of_cycle_4_of_capecitabine_treatment",
      "HF_QoL_at_the_end_of_capecitabine_treatment"),
    c("QLQ_C30_at_baseline", "QLQ_C30_at_the_end_of_cycle_4_of_capecitabine_treatment",
      "QLQ_C30_at_the_end_of_capecitabine_treatment"),
    c("QLQ_BR23_at_baseline", "QLQ_BR23_at_the_end_of_cycle_4_of_capecitabine_treatment",
      "QLQ_BR23_at_the_end_of_capecitabine_treatment")
  )
  need(all(c("ID", as.vector(source_vars)) %in% names(raw)),
       paste("workbook missing:", paste(setdiff(c("ID", as.vector(source_vars)),
                                             names(raw)), collapse = ", ")))
  ids <- suppressWarnings(as.numeric(raw$ID))
  need(nrow(raw) == 234L && all(!is.na(ids) & is.finite(ids) &
                                    ids >= 1 & ids == floor(ids)) &&
             !anyDuplicated(ids), "workbook IDs must be 234 distinct integers")
  raw_ids <- paste0("GLORIOUS-", as.integer(ids))
  need(setequal(raw_ids, a$USUBJID), "workbook and ADSL participants differ")
  raw <- raw[match(a$USUBJID, raw_ids), , drop = FALSE]
  rownames(raw) <- NULL

  release_scores <- lapply(seq_len(3L), function(k) {
    vapply(seq_len(3L), function(j) score(raw[[source_vars[k, j]]],
                                          source_vars[k, j]), numeric(234L))
  })
  for (j in seq_len(3L)) {
    need(same(release_scores[[1L]][, j], qval[seq(j, 702L, by = 3L)]),
         paste("HF-QoL disagrees between QS and workbook at", visits[j]))
  }
  need(all(vapply(release_scores, function(s) all(colSums(is.na(s)) == 4L),
                  logical(1L))), "expected four missing source scores per visit")

  codes <- c("HFQOL", "C30TOT", "BR23TOT")
  labels <- c("HF-QoL released daily activity total",
              "QLQ-C30 source-reported total (unverified)",
              "QLQ-BR23 source-reported total (unverified)")
  descriptions <- c("RELEASED HF-QOL TOTAL (LOCAL)",
                    "SOURCE-REPORTED EORTC TOTAL (UNVERIFIED)",
                    "SOURCE-REPORTED EORTC TOTAL (UNVERIFIED)")
  mapping <- rbind(c("M33", "M36", "M39"), c("M34", "M37", "M40"),
                   c("M35", "M38", "M41"))
  out <- vector("list", 9L)
  for (k in seq_len(3L)) for (j in seq_len(3L)) {
    x <- a[, fields, drop = FALSE]
    x$ASEQ <- as.integer((k - 1L) * 3L + j)
    x$PARAMCD <- codes[k]
    x$PARAM <- labels[k]
    x$PARAMN <- as.integer(k)
    x$AVISITN <- as.integer(j)  # Analysis visit, not unresolved SDTM VISITNUM.
    x$AVISIT <- visits[j]
    x$AVAL <- if (k == 1L) qval[seq(j, 702L, by = 3L)] else release_scores[[k]][, j]
    x$BASE <- release_scores[[k]][, 1L]
    x$CHG <- if (j == 1L) rep(NA_real_, nrow(a)) else x$AVAL - x$BASE
    x$ABLFL <- ifelse(j == 1L & !is.na(x$AVAL), "Y", NA_character_)
    x$ANL01FL <- ifelse(k == 1L & j > 1L & !is.na(x$AVAL) &
                          !is.na(x$BASE), "Y", NA_character_)
    x$MISSINGFL <- ifelse(is.na(x$AVAL), "Y", NA_character_)
    x$SCORETYP <- descriptions[k]
    x$SRCFILE <- if (k == 1L) "qs.csv" else "Anonymised_data.xlsx"
    x$SRCVAR <- if (k == 1L) "QSSTRESN" else source_vars[k, j]
    x$SRCMAPID <- mapping[k, j]
    x$QSSEQ <- if (k == 1L) q$QSSEQ[seq(j, 702L, by = 3L)] else NA_character_
    out[[(k - 1L) * 3L + j]] <- x
  }
  x <- do.call(rbind, out)
  x <- x[order(match(x$USUBJID, a$USUBJID), x$ASEQ), , drop = FALSE]
  rownames(x) <- NULL
  need(nrow(x) == 2106L && !anyDuplicated(x[c("USUBJID", "PARAMCD", "AVISITN")]) &&
             sum(is.na(x$AVAL)) == 36L &&
             sum(x$ANL01FL == "Y", na.rm = TRUE) == 460L,
       "ADQS count, uniqueness, missingness or model-record check failed")
  save_csv(x, "data/adam/adqs.csv")
  message("ADQS Day 5 built: 2,106 records; 234 participants; 3 parameters; ",
          "36 missing scores; HF-QoL post-baseline model records=460.")
  invisible(x)
}

build_glorious_adqs()
