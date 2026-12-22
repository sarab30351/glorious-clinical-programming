# GLORIOUS | Day 4 independent ADTTE QC

check_glorious_adtte <- function() {
  need <- function(ok, why) {
    if (!isTRUE(ok)) stop("ADTTE QC FAILED: ", why, call. = FALSE)
  }
  read_text <- function(path, fields) {
    need(file.exists(path), paste("missing", path))
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    need(all(fields %in% names(x)), paste("missing columns in", path,
                                        paste(setdiff(fields, names(x)), collapse = ", ")))
    x
  }
  fields <- c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P", "TRT01PN",
              "HRSTAT", "HRSTATN", "ITTFL", "PPFL", "ASEQ", "PARAMCD",
              "PARAM", "PARAMN", "STARTDT", "ADT", "AVAL", "AVALU",
              "CNSR", "EVNTDESC", "ANL01FL", "SRCFILE", "SRCVAR", "SRCSTVAR")
  x <- read_text("data/adam/adtte.csv", fields)
  a <- read_text("data/adam/adsl.csv", c(fields[1:10], "RANDDT"))
  src <- read_text("data/survival_followup.csv",
                   c("USUBJID", "RANDDT", "DFSFUDT", "DFSEVENT", "OSFUDT", "OSEVENT"))
  dm <- read_text("data/sdtm/dm.csv", c("USUBJID", "RFSTDTC", "DTHDTC", "DTHFL"))
  ss <- read_text("data/sdtm/ss.csv", c("USUBJID", "SSTESTCD", "SSORRES", "SSSTRESC", "SSDTC"))

  need(nrow(x) == 468L && length(unique(x$USUBJID)) == 234L &&
         !anyNA(x$USUBJID), "expected 468 records for 234 participants")
  need(!anyDuplicated(x[c("USUBJID", "PARAMCD")]) &&
         identical(sort(unique(x$PARAMCD)), c("DFS", "OS")),
       "unexpected parameter set or duplicate participant-parameter key")
  for (id in c("DFS", "OS")) {
    need(sum(x$PARAMCD == id) == 234L, paste(id, "has wrong coverage"))
  }
  need(nrow(src) == 234L && !anyDuplicated(src$USUBJID) &&
         nrow(a) == 234L && !anyDuplicated(a$USUBJID) &&
         nrow(dm) == 234L && !anyDuplicated(dm$USUBJID) &&
         nrow(ss) == 234L && !anyDuplicated(ss$USUBJID) &&
         setequal(src$USUBJID, a$USUBJID) &&
         setequal(a$USUBJID, dm$USUBJID) &&
         setequal(a$USUBJID, ss$USUBJID),
       "source, ADSL, DM and SS must have identical participant sets")
  src <- src[match(a$USUBJID, src$USUBJID), , drop = FALSE]
  dm <- dm[match(a$USUBJID, dm$USUBJID), , drop = FALSE]
  ss <- ss[match(a$USUBJID, ss$USUBJID), , drop = FALSE]
  need(all(a$RANDDT == src$RANDDT & a$RANDDT == dm$RFSTDTC),
       "randomization date disagrees across source/ADSL/DM")
  need(all(ss$SSTESTCD == "SURVSTAT" & ss$SSDTC == src$OSFUDT &
             ss$SSORRES == src$OSEVENT &
             ss$SSSTRESC == ifelse(src$OSEVENT == "1", "DEAD", "ALIVE")),
       "OS date or death status does not agree with SS")
  need(all((dm$DTHFL == "Y" & !is.na(dm$DTHFL)) == (src$OSEVENT == "1")) &&
         all(ifelse(src$OSEVENT == "1", dm$DTHDTC == src$OSFUDT,
                    is.na(dm$DTHDTC))),
       "OS event/date does not agree with DM death fields")
  need(all(src$DFSEVENT %in% c("0", "1") & src$OSEVENT %in% c("0", "1")) &&
         all(src$OSEVENT == "0" | src$DFSEVENT == "1"),
       "unexpected status or death absent from DFS composite")

  for (id in c("DFS", "OS")) {
    q <- x[x$PARAMCD == id, , drop = FALSE]
    q <- q[match(a$USUBJID, q$USUBJID), , drop = FALSE]
    need(identical(q$USUBJID, a$USUBJID), paste(id, "participant mismatch"))
    for (v in c("STUDYID", "SUBJID", "SITEID", "TRT01P", "TRT01PN",
                "HRSTAT", "HRSTATN", "ITTFL", "PPFL")) {
      need(identical(q[[v]], a[[v]]), paste(id, "ADSL variable mismatch:", v))
    }
    end <- if (id == "DFS") src$DFSFUDT else src$OSFUDT
    event <- if (id == "DFS") src$DFSEVENT else src$OSEVENT
    date_var <- if (id == "DFS") "DFS_follow_up_time" else "OS_follow_up_time"
    stat_var <- if (id == "DFS") "Recurrence_or_death_status" else "Death_status"
    label <- if (id == "DFS") "Disease-Free Survival" else "Overall Survival"
    number <- if (id == "DFS") "1" else "2"
    days <- as.integer(as.Date(end) - as.Date(a$RANDDT))
    need(!anyNA(days) && all(days >= 0) && all(!is.na(as.Date(end))),
         paste(id, "invalid or negative follow-up duration"))
    need(identical(q$ASEQ, rep(number, nrow(q))) &&
           identical(q$PARAMN, rep(number, nrow(q))) &&
           identical(q$PARAM, rep(label, nrow(q))),
         paste(id, "metadata mismatch"))
    need(identical(q$STARTDT, a$RANDDT) && identical(q$ADT, end) &&
           identical(q$AVAL, as.character(days)) &&
           identical(q$CNSR, as.character(1L - as.integer(event))),
         paste(id, "date, duration or censor status mismatch"))
    ev_desc <- ifelse(event == "1", if (id == "DFS") "RECURRENCE OR DEATH" else "DEATH",
                      "CENSORED AT RELEASED FOLLOW-UP DATE")
    need(identical(q$EVNTDESC, ev_desc) &&
           all(q$ANL01FL == "Y" & q$AVALU == "DAYS" &
                 q$SRCFILE == "Anonymised_data.xlsx" &
                 q$SRCVAR == date_var & q$SRCSTVAR == stat_var),
         paste(id, "event description, flag, unit or source provenance mismatch"))
  }
  need(sum(x$PARAMCD == "DFS" & x$CNSR == "0") == 8L &&
         sum(x$PARAMCD == "OS" & x$CNSR == "0") == 4L,
       "overall event totals differ from original release")
  need(sum(x$PARAMCD == "DFS" & x$CNSR == "0" & x$TRT01PN == "1") == 3L &&
         sum(x$PARAMCD == "DFS" & x$CNSR == "0" & x$TRT01PN == "0") == 5L &&
         sum(x$PARAMCD == "OS" & x$CNSR == "0" & x$TRT01PN == "1") == 1L &&
         sum(x$PARAMCD == "OS" & x$CNSR == "0" & x$TRT01PN == "0") == 3L,
       "treatment-specific event totals disagree with source")
  message("ADTTE Day 4 QC PASSED: 234 participants, 468 records, 2 parameters; ",
          "DFS events 3 vs 5; OS deaths 1 vs 3 (MEC vs PBO).")
  invisible(TRUE)
}

check_glorious_adtte()
