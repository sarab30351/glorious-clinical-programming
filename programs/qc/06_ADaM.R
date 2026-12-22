# GLORIOUS | Day 6: Run individual QC and cross-dataset integration QC.

run_glorious_day6_qc <- function() {
  qc_dir <- file.path("programs", "qc")
  if (!dir.exists(qc_dir)) {
    stop("Day 6: set the working directory to the repository root (check getwd()).",
         call. = FALSE)
  }

  # Day 3 QC supersedes Day 2's ADHFS QC.
  scripts <- c(
    "01_validate_adsl_ADaM.R",
    "03_validate_adhfs_ADaM.R",
    "04_validate_adtte_ADaM.R",
    "05_validate_adqs_ADaM.R",
    "06_validate_integration_ADaM.R"
  )

  for (script in scripts) {
    path <- file.path(qc_dir, script)
    if (!file.exists(path)) {
      stop("Day 6: missing ", path, call. = FALSE)
    }
    message("Running: ", path)
    tryCatch(
      source(path, local = new.env(parent = globalenv())),
      error = function(e) {
        stop("Day 6 halted at ", script, ": ", conditionMessage(e),
             call. = FALSE)
      }
    )
  }

  message("GLORIOUS Day 6: all four dataset QCs and integration QC PASSED.")
  invisible(TRUE)
}

run_glorious_day6_qc()
