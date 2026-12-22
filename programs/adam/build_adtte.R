# GLORIOUS | Day 4: ADTTE (public-data DFS and OS)

build_glorious_adtte <- function() {
  need <- function(ok, message) {
    if (!isTRUE(ok)) stop("ADTTE build: ", message, call. = FALSE)
  }
  read_text <- function(path, fields) {
    need(file.exists(path), paste("missing", path, "(check getwd())"))
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    need(all(fields %in% names(x)), paste("missing columns in", path,
                                        paste(setdiff(fields, names(x)), collapse = ", ")))
    x
  }
  date_value <- function(x, label) {
    need(all(!is.na(x) & grepl("^[0-9]{4}-[0-9]{2}-[0-9]{2}$", x)),
         paste(label, "contains missing or non-ISO dates"))
    y <- as.Date(x, format = "%Y-%m-%d")
    need(!anyNA(y) && all(format(y, "%Y-%m-%d") == x),
         paste(label, "contains invalid dates"))
    y
  }
  excel_date <- function(x, label) {
    if (inherits(x, "Date")) {
      d <- x
    } else if (inherits(x, "POSIXt")) {
      d <- as.Date(x, tz = "UTC")
    } else if (is.numeric(x)) {
      d <- as.Date(x, origin = "1899-12-30")
    } else {
      z <- trimws(as.character(x))
      serial <- !is.na(z) & grepl("^[0-9]{4,5}(\\.0+)?$", z)
      d <- as.Date(rep(NA_character_, length(z)), format = "%Y-%m-%d")
      d[serial] <- as.Date(as.numeric(z[serial]), origin = "1899-12-30")
      d[!serial] <- as.Date(z[!serial], format = "%Y-%m-%d")
    }
    need(length(d) == length(x) && !anyNA(d),
         paste(label, "has an unrecognized or missing Excel date"))
    format(d, "%Y-%m-%d")
  }
  save_csv <- function(x, path, label) {
    dir.create(dirname(path), showWarnings = FALSE, recursive = TRUE)
    tmp <- tempfile(pattern = "glorious_", tmpdir = dirname(path), fileext = ".csv")
    on.exit(if (file.exists(tmp)) unlink(tmp), add = TRUE)
    write.csv(x, tmp, row.names = FALSE, na = "")
    if (file.exists(path)) {
      if (identical(unname(tools::md5sum(path)), unname(tools::md5sum(tmp)))) {
        message(label, " unchanged; existing output retained.")
        return(invisible(FALSE))
      }
      backup <- file.path(dirname(path), paste0(
        sub("\\.csv$", "", basename(path)), "_backup_",
        format(Sys.time(), "%Y%m%d_%H%M%S"), ".csv"))
      need(!file.exists(backup) && file.copy(path, backup),
           paste("could not safely back up existing", label))
      message("Backed up previous ", label, " to ", backup)
    }
    need(file.copy(tmp, path, overwrite = TRUE), paste("could not write", label))
    invisible(TRUE)
  }

  adsl_fields <- c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P",
                   "TRT01PN", "HRSTAT", "HRSTATN", "ITTFL", "PPFL")
  a <- read_text("data/adam/adsl.csv", c(adsl_fields, "RANDDT"))
  need(nrow(a) == 234L && !anyNA(a$USUBJID) && !anyDuplicated(a$USUBJID),
       "ADSL must contain 234 distinct participants")
  need(all(a$STUDYID == "GLORIOUS" & a$ITTFL == "Y" &
             a$TRT01PN %in% c("0", "1") & a$PPFL %in% c("Y", "N")),
       "unexpected ADSL treatment or analysis-population values")

  # Generate the staged survival source directly from the released workbook.
  candidates <- c("data/Anonymised_data.xlsx", "data/raw/Anonymised_data.xlsx",
                  "Anonymised_data.xlsx")
  workbook <- candidates[file.exists(candidates)]
  need(length(workbook) > 0L,
       paste("missing Anonymised_data.xlsx; place it at", candidates[1],
             "(or in the repository root)"))
  need(requireNamespace("readxl", quietly = TRUE),
       "readxl is required; install once with install.packages('readxl')")
  raw <- as.data.frame(readxl::read_excel(workbook[1], sheet = "Sheet1"),
                       stringsAsFactors = FALSE)
  required <- c("ID", "Randomization_time", "DFS_follow_up_time",
                "Recurrence_or_death_status", "OS_follow_up_time", "Death_status")
  need(all(required %in% names(raw)),
       paste("missing workbook columns:", paste(setdiff(required, names(raw)), collapse = ", ")))
  id <- suppressWarnings(as.numeric(raw$ID))
  need(nrow(raw) == 234L && !anyNA(id) && all(is.finite(id) & id >= 1 & id == floor(id)) &&
         !anyDuplicated(id), "workbook must have 234 distinct integer IDs")
  event_code <- function(x, label) {
    z <- trimws(as.character(x))
    need(all(!is.na(z) & z %in% c("0", "1")), paste(label, "must contain only 0/1"))
    z
  }
  s <- data.frame(
    USUBJID = paste0("GLORIOUS-", as.integer(id)),
    RANDDT = excel_date(raw$Randomization_time, "Randomization_time"),
    DFSFUDT = excel_date(raw$DFS_follow_up_time, "DFS_follow_up_time"),
    DFSEVENT = event_code(raw$Recurrence_or_death_status, "Recurrence_or_death_status"),
    OSFUDT = excel_date(raw$OS_follow_up_time, "OS_follow_up_time"),
    OSEVENT = event_code(raw$Death_status, "Death_status"),
    stringsAsFactors = FALSE
  )
  need(setequal(a$USUBJID, s$USUBJID),
       "source workbook and ADSL participant sets differ")
  s <- s[match(a$USUBJID, s$USUBJID), , drop = FALSE]
  rownames(s) <- NULL

  start <- date_value(a$RANDDT, "ADSL.RANDDT")
  source_start <- date_value(s$RANDDT, "source.Randomization_time")
  need(all(start == source_start), "source randomization dates disagree with ADSL")
  dfs_date <- date_value(s$DFSFUDT, "source.DFS_follow_up_time")
  os_date <- date_value(s$OSFUDT, "source.OS_follow_up_time")
  need(all(start <= dfs_date & dfs_date <= os_date),
       "survival follow-up predates randomization or DFS extends beyond OS follow-up")
  need(all(s$OSEVENT == "0" | s$DFSEVENT == "1"),
       "a recorded death is missing from the released DFS composite")
  need(sum(s$DFSEVENT == "1") == 8L && sum(s$OSEVENT == "1") == 4L,
       "released survival event totals differ from expected 8 DFS / 4 OS")

  make_parameter <- function(code, label, number, end, event,
                             date_field, status_field) {
    x <- a[, adsl_fields, drop = FALSE]
    x$TRT01PN <- as.integer(x$TRT01PN)
    x$HRSTATN <- as.integer(x$HRSTATN)
    x$ASEQ <- as.integer(number)
    x$PARAMCD <- code
    x$PARAM <- label
    x$PARAMN <- as.integer(number)
    x$STARTDT <- format(start, "%Y-%m-%d")
    x$ADT <- format(end, "%Y-%m-%d")
    x$AVAL <- as.integer(end - start)
    x$AVALU <- "DAYS"
    x$CNSR <- as.integer(1L - as.integer(event))
    x$EVNTDESC <- ifelse(event == "1",
                        if (code == "DFS") "RECURRENCE OR DEATH" else "DEATH",
                        "CENSORED AT RELEASED FOLLOW-UP DATE")
    x$ANL01FL <- "Y"
    x$SRCFILE <- "Anonymised_data.xlsx"
    x$SRCVAR <- date_field
    x$SRCSTVAR <- status_field
    x
  }
  out <- rbind(
    make_parameter("DFS", "Disease-Free Survival", 1L, dfs_date, s$DFSEVENT,
                   "DFS_follow_up_time", "Recurrence_or_death_status"),
    make_parameter("OS", "Overall Survival", 2L, os_date, s$OSEVENT,
                   "OS_follow_up_time", "Death_status")
  )
  out <- out[order(match(out$USUBJID, a$USUBJID), out$ASEQ), , drop = FALSE]
  rownames(out) <- NULL
  need(nrow(out) == 468L && !anyDuplicated(out[c("USUBJID", "PARAMCD")]) &&
         all(out$AVAL >= 0), "invalid ADTTE record count, key or durations")

  # Commit staged input only after data-level checks and ADTTE derivation pass.
  save_csv(s, "data/survival_followup.csv", "Survival source extract")
  save_csv(out, "data/adam/adtte.csv", "ADTTE")
  message("ADTTE Day 4 built: 468 records, 234 participants, 2 parameters; ",
          "DFS events=8; OS deaths=4.")
  invisible(out)
}

build_glorious_adtte()
