# GLORIOUS | Day 6: Cross-dataset ADaM integration QC

check_glorious_adam_integration <- function() {
  read_adam <- function(name, fields) {
    path <- file.path("data", "adam", paste0(name, ".csv"))
    if (!file.exists(path)) {
      stop("Day 6: missing ", path, ". Run the individual build script first.",
           call. = FALSE)
    }
    x <- read.csv(path, colClasses = "character", na.strings = "",
                  check.names = FALSE, stringsAsFactors = FALSE)
    missing <- setdiff(fields, names(x))
    if (length(missing)) {
      stop("Day 6: ", path, " is missing: ", paste(missing, collapse = ", "),
           call. = FALSE)
    }
    x
  }
  equal <- function(x, y) {
    length(x) == length(y) &&
      identical(is.na(x), is.na(y)) &&
      all(x[!is.na(x)] == y[!is.na(y)])
  }
  numeric_value <- function(x) suppressWarnings(as.numeric(x))
  numeric_equal <- function(x, y) {
    a <- numeric_value(x)
    b <- numeric_value(y)
    length(a) == length(b) && identical(is.na(a), is.na(b)) &&
      !any(!is.na(x) & is.na(a)) && !any(!is.na(y) & is.na(b)) &&
      all(abs(a[!is.na(a)] - b[!is.na(b)]) < 1e-8)
  }
  one_per <- function(x, cols) !anyDuplicated(x[, cols, drop = FALSE])
  count <- function(x, value) sum(x == value, na.rm = TRUE)
  checks <- list()
  add <- function(id, ok, expected, observed, note = "") {
    checks[[length(checks) + 1L]] <<- data.frame(
      Check = id, Status = if (isTRUE(ok)) "PASS" else "FAIL",
      Expected = as.character(expected), Observed = as.character(observed),
      Note = note, stringsAsFactors = FALSE
    )
  }
  roster <- c("STUDYID", "USUBJID", "SUBJID", "SITEID", "TRT01P",
              "TRT01PN", "HRSTAT", "HRSTATN", "ITTFL", "PPFL")
  adsl_fields <- c(roster, "RANDDT", "AGE", "AGEGR1", "MENOSTAT",
                   "TNMSTAGE", "CHEMOGRP", "CAPDOSE", "SAFFL")
  hfs_fields <- c(roster, "PARAMCD", "AVAL", "CYCLE", "AVALU", "ANL01FL")
  tte_fields <- c(roster, "PARAMCD", "STARTDT", "ADT", "AVAL", "AVALU",
                  "CNSR", "ANL01FL")
  qs_fields <- c(roster, "PARAMCD", "AVISITN", "AVAL", "BASE", "CHG",
                 "ABLFL", "ANL01FL", "MISSINGFL", "SCORETYP", "SRCFILE")

  a <- read_adam("adsl", adsl_fields)
  h <- read_adam("adhfs", hfs_fields)
  t <- read_adam("adtte", tte_fields)
  q <- read_adam("adqs", qs_fields)

  add("ADSL: structure", nrow(a) == 234L && ncol(a) == 33L &&
        one_per(a, "USUBJID") && !anyNA(a$USUBJID),
      "234 participants; 33 columns; unique USUBJID",
      paste(nrow(a), "participants;", ncol(a), "columns"))
  add("ADSL: randomized arms", all(a$ITTFL == "Y") &&
        count(a$TRT01PN, "0") == 117L && count(a$TRT01PN, "1") == 117L,
      "117 placebo; 117 methylcobalamin", paste(
        count(a$TRT01PN, "0"), "placebo;", count(a$TRT01PN, "1"), "methylcobalamin"))
  add("ADSL: reconstructed PP", count(a$PPFL, "Y") == 230L &&
        count(a$PPFL, "N") == 4L &&
        sum(a$PPFL == "Y" & a$TRT01PN == "0") == 115L &&
        sum(a$PPFL == "Y" & a$TRT01PN == "1") == 115L,
      "230 PP (115 per arm); 4 excluded", paste(count(a$PPFL, "Y"), "PP"),
      "Operational adherence-based PP; not verified protocol PP")
  add("ADSL: safety status", all(is.na(a$SAFFL)), "SAFFL missing for all",
      paste(sum(!is.na(a$SAFFL)), "nonmissing"),
      "Actual dose receipt is not established in the public release")
  add("ADSL: baseline completeness",
      all(complete.cases(a[, c("AGE", "AGEGR1", "MENOSTAT", "TNMSTAGE",
                               "HRSTAT", "SITEID", "CAPDOSE")])) &&
        all(!is.na(a$CHEMOGRP)),
      "All seven SAP baseline characteristics populated",
      paste(sum(!complete.cases(a[, c("AGE", "AGEGR1", "MENOSTAT", "TNMSTAGE",
                                      "HRSTAT", "SITEID", "CAPDOSE", "CHEMOGRP")])),
            "participants with >=1 missing baseline value"))

  for (id in c("ADHFS", "ADTTE", "ADQS")) {
    z <- switch(id, ADHFS = h, ADTTE = t, ADQS = q)
    roster_ok <- setequal(z$USUBJID, a$USUBJID) && !anyNA(z$USUBJID)
    add(paste0(id, ": participant roster"), roster_ok,
        "Same 234 participants as ADSL", paste(length(unique(z$USUBJID)), "distinct"))
    i <- match(z$USUBJID, a$USUBJID)
    matching <- roster_ok && all(vapply(setdiff(roster, "USUBJID"),
                                        function(v) equal(z[[v]], a[[v]][i]), logical(1)))
    add(paste0(id, ": inherited ADSL variables"), matching,
        "All 9 shared subject-level fields equal ADSL", if (matching) "Matched" else "Mismatch")
  }

  expected_hfs <- c("HFS2PLUS", "HFSFINAL", paste0("HFSCYC", 1:8),
                    "HFS2ONLY", "HFS3ONLY", "HFSMOD", "NHFSMOD", "HFSONSET")
  hcounts <- table(h$PARAMCD)
  add("ADHFS: parameter/record structure", nrow(h) == 3327L &&
        setequal(unique(h$PARAMCD), expected_hfs) &&
        one_per(h, c("USUBJID", "PARAMCD")) &&
        all(hcounts[setdiff(expected_hfs, "HFSONSET")] == 234L) &&
        count(h$PARAMCD, "HFSONSET") == 51L,
      "3327 records; 15 parameters; 51 case-only onset records",
      paste(nrow(h), "records;", length(unique(h$PARAMCD)), "parameters"))
  hwide <- function(code) {
    z <- h[h$PARAMCD == code, , drop = FALSE]
    z[match(a$USUBJID, z$USUBJID), , drop = FALSE]$AVAL
  }
  grade <- numeric_value(hwide("HFSFINAL"))
  binary <- numeric_value(hwide("HFS2PLUS"))
  grade2 <- numeric_value(hwide("HFS2ONLY"))
  grade3 <- numeric_value(hwide("HFS3ONLY"))
  outcome_ok <- length(grade) == 234L && !anyNA(grade) &&
    all(grade %in% 0:3) && numeric_equal(binary, as.integer(grade >= 2L)) &&
    numeric_equal(grade2, as.integer(grade == 2L)) &&
    numeric_equal(grade3, as.integer(grade == 3L))
  add("ADHFS: primary/grade consistency", outcome_ok,
      "Binary primary and grade 2/3 agree with adjudicated grade",
      if (outcome_ok) "Consistent" else "Inconsistent")
  add("ADHFS: primary treatment events", sum(binary[a$TRT01PN == "1"] == 1L) == 17L &&
        sum(binary[a$TRT01PN == "0"] == 1L) == 34L,
      "17 methylcobalamin; 34 placebo",
      paste(sum(binary[a$TRT01PN == "1"] == 1L), "methylcobalamin;",
            sum(binary[a$TRT01PN == "0"] == 1L), "placebo"))
  onset <- h[h$PARAMCD == "HFSONSET", , drop = FALSE]
  onset_days <- numeric_value(onset$AVAL)
  add("ADHFS: case-only onset", nrow(onset) == 51L &&
        setequal(onset$USUBJID, a$USUBJID[binary == 1L]) &&
        all(!is.na(onset_days) & onset_days > 0),
      "51 event cases; positive onset times; no invented noncase times",
      paste(nrow(onset), "onset records"), "Case-only descriptive endpoint")
  cycle <- h[grepl("^HFSCYC[1-8]$", h$PARAMCD), , drop = FALSE]
  add("ADHFS: cycle grades", nrow(cycle) == 1872L &&
        all(cycle$AVAL %in% as.character(0:3)) &&
        all(cycle$CYCLE %in% as.character(1:8)),
      "8 x 234 source-coded grades in 0:3", paste(nrow(cycle), "records"),
      "Recorded zero does not prove an assessment occurred")
  mods <- h[h$PARAMCD %in% c("HFSMOD", "NHFSMOD"), , drop = FALSE]
  add("ADHFS: dose-modification categories", nrow(mods) == 468L &&
        all(mods$AVAL %in% c("0", "25", "50", "100")),
      "0, 25, 50 or 100 percent", paste(nrow(mods), "records"),
      "Modification dates are unavailable")

  add("ADTTE: structure", nrow(t) == 468L &&
        setequal(t$PARAMCD, c("DFS", "OS")) &&
        one_per(t, c("USUBJID", "PARAMCD")) &&
        all(table(t$PARAMCD) == 234L),
      "468 records; 234 per DFS/OS; unique participant/parameter",
      paste(nrow(t), "records"))
  start <- as.Date(t$STARTDT)
  end <- as.Date(t$ADT)
  days <- numeric_value(t$AVAL)
  add("ADTTE: durations/dates", all(!is.na(start) & !is.na(end) &
        !is.na(days) & days >= 0 & days == as.integer(end - start)) &&
        all(t$AVALU == "DAYS") && all(t$ANL01FL == "Y"),
      "Date subtraction equals nonnegative AVAL in days",
      paste(sum(is.na(days) | days < 0), "missing/negative values"))
  add("ADTTE: randomization origin", all(t$STARTDT == a$RANDDT[match(t$USUBJID, a$USUBJID)]),
      "All STARTDT match ADSL.RANDDT", "Cross-dataset comparison")
  add("ADTTE: censoring", all(t$CNSR %in% c("0", "1")),
      "0=event, 1=censored", paste(sort(unique(t$CNSR)), collapse = ","))
  dfs <- t[t$PARAMCD == "DFS", , drop = FALSE]
  os <- t[t$PARAMCD == "OS", , drop = FALSE]
  dfs <- dfs[match(a$USUBJID, dfs$USUBJID), , drop = FALSE]
  os <- os[match(a$USUBJID, os$USUBJID), , drop = FALSE]
  add("ADTTE: DFS events", count(dfs$CNSR, "0") == 8L &&
        sum(dfs$CNSR == "0" & a$TRT01PN == "1") == 3L &&
        sum(dfs$CNSR == "0" & a$TRT01PN == "0") == 5L,
      "8 total: 3 methylcobalamin, 5 placebo", paste(count(dfs$CNSR, "0"), "events"))
  add("ADTTE: OS events", count(os$CNSR, "0") == 4L &&
        sum(os$CNSR == "0" & a$TRT01PN == "1") == 1L &&
        sum(os$CNSR == "0" & a$TRT01PN == "0") == 3L,
      "4 total: 1 methylcobalamin, 3 placebo", paste(count(os$CNSR, "0"), "events"))
  add("ADTTE: DFS/OS chronology", all(as.Date(dfs$ADT) <= as.Date(os$ADT)) &&
        all(os$CNSR != "0" | dfs$CNSR == "0"),
      "DFS follow-up no later than OS; deaths in DFS composite", "Cross-parameter comparison",
      "DFS censoring is based on released follow-up, not full protocol rules")

  add("ADQS: structure", nrow(q) == 2106L &&
        one_per(q, c("USUBJID", "PARAMCD", "AVISITN")) &&
        setequal(q$PARAMCD, c("HFQOL", "C30TOT", "BR23TOT")) &&
        setequal(q$AVISITN, c("1", "2", "3")) &&
        all(table(q$PARAMCD, q$AVISITN) == 234L),
      "2106 records; 3 parameters x 3 visits x 234 subjects",
      paste(nrow(q), "records"))
  add("ADQS: missingness", sum(is.na(q$AVAL)) == 36L &&
        all(ifelse(is.na(q$AVAL), q$MISSINGFL == "Y", is.na(q$MISSINGFL))),
      "36 missing AVAL; flags identify those records",
      paste(sum(is.na(q$AVAL)), "missing scores"))
  base_ok <- TRUE
  change_ok <- TRUE
  for (code in c("HFQOL", "C30TOT", "BR23TOT")) {
    z <- q[q$PARAMCD == code, , drop = FALSE]
    b <- z[z$AVISITN == "1", , drop = FALSE]
    b <- b[match(a$USUBJID, b$USUBJID), , drop = FALSE]
    if (nrow(b) != 234L || !identical(b$USUBJID, a$USUBJID)) {
      base_ok <- FALSE
      change_ok <- FALSE
      next
    }
    for (j in c("1", "2", "3")) {
      p <- z[z$AVISITN == j, , drop = FALSE]
      p <- p[match(a$USUBJID, p$USUBJID), , drop = FALSE]
      base_ok <- base_ok && numeric_equal(p$BASE, b$AVAL)
      expected_chg <- if (j == "1") rep(NA_real_, 234L) else
        numeric_value(p$AVAL) - numeric_value(b$AVAL)
      change_ok <- change_ok && numeric_equal(p$CHG, expected_chg)
    }
  }
  add("ADQS: baseline propagation", base_ok,
      "BASE equals each subject's baseline AVAL at all visits",
      if (base_ok) "Matched" else "Mismatch")
  add("ADQS: change from baseline", change_ok,
      "CHG = postbaseline AVAL - BASE; baseline CHG missing",
      if (change_ok) "Matched" else "Mismatch")
  baseline_flag <- q$AVISITN == "1" & !is.na(q$AVAL)
  analysis_flag <- q$PARAMCD == "HFQOL" & q$AVISITN %in% c("2", "3") &
    !is.na(q$AVAL) & !is.na(q$BASE)
  add("ADQS: baseline/analysis flags",
      all(ifelse(baseline_flag, q$ABLFL == "Y", is.na(q$ABLFL))) &&
        all(ifelse(analysis_flag, q$ANL01FL == "Y", is.na(q$ANL01FL))) &&
        sum(analysis_flag) == 460L,
      "460 HF-QoL postbaseline model records; other parameters not flagged",
      paste(sum(q$ANL01FL == "Y", na.rm = TRUE), "flagged"))
  eortc <- q$PARAMCD %in% c("C30TOT", "BR23TOT")
  add("ADQS: EORTC qualified origin",
      all(grepl("UNVERIFIED", q$SCORETYP[eortc], fixed = TRUE)) &&
        all(q$SRCFILE[eortc] == "Anonymised_data.xlsx"),
      "Source-reported unverified EORTC totals, not standard scale labels",
      if (all(grepl("UNVERIFIED", q$SCORETYP[eortc], fixed = TRUE)))
        "Qualified" else "Missing qualification")

  results <- do.call(rbind, checks)
  results$CheckedAt <- format(Sys.time(), "%Y-%m-%d %H:%M:%S %Z")
  output <- "docs/ADaM_Day6_validation_report.csv"
  if (!dir.exists(dirname(output))) {
    stop("Day 6: missing docs/ directory. Run from repository root.", call. = FALSE)
  }
  write.csv(results, output, row.names = FALSE, na = "")
  fails <- results[results$Status == "FAIL", "Check"]
  message("Day 6 integration QC: ", sum(results$Status == "PASS"),
          "/", nrow(results), " checks passed. Report: ", output)
  if (length(fails)) {
    stop("Day 6 integration QC FAILED: ", paste(fails, collapse = "; "),
         call. = FALSE)
  }
  message("Day 6 integration QC PASSED. This does not imply full CDISC conformance ",
          "or completion of SAP statistical analyses.")
  invisible(results)
}

check_glorious_adam_integration()
