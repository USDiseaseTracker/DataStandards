#!/usr/bin/env Rscript
# Build the MMWR week-to-month crosswalk (R version of build_mmwr_crosswalk.py).
#
# Writes examples-and-templates/MMWR_week_to_month_crosswalk.csv with columns
# mmwr_week, mmwr_year, start, end, month. Output is identical to the Python
# script's.
#
# MMWR weeks (CDC): weeks run Sunday to Saturday; week 1 of a year is the first
# week with at least 4 days in that calendar year.
#
# Month rule (majority of days): each MMWR week is assigned to the calendar
# month holding at least 4 of its 7 days, which is always the month of the
# week's Wednesday (start Sunday + 3 days). Weeks are never split, so each month
# gets 4 or 5 weeks; week 1 always maps to January and the last week (52 or 53)
# to December.
#
# Month labels match the `mmwr_month` values in the USDT data dictionary.
#
# Base R only; no packages needed.
#
# Usage (from the repository root):
#   Rscript scripts/build_mmwr_crosswalk.R                  # write the CSV
#   Rscript scripts/build_mmwr_crosswalk.R --check          # report differences, exit 1 if any
#   Rscript scripts/build_mmwr_crosswalk.R --years 2025 2028 --out path.csv
#
# Or, inside an R session:
#   source("scripts/build_mmwr_crosswalk.R")   # defines the functions, writes nothing
#   build_mmwr_crosswalk(2025, 2028)           # returns a data frame

MONTH_LABELS <- c("Jan", "Feb", "March", "April", "May", "June",
                  "July", "August", "Sept", "Oct", "Nov", "Dec")
DEFAULT_YEARS <- c(2025L, 2028L)

# Sunday that starts MMWR week 1 of `year`.
mmwr_week1_start <- function(year) {
  jan1 <- as.Date(sprintf("%d-01-01", year))
  sunday <- jan1 - as.POSIXlt(jan1)$wday  # Sunday on/before Jan 1 (wday: 0 = Sunday)
  if (as.integer(jan1 - sunday) <= 3) sunday else sunday + 7
}

mmwr_weeks <- function(year) {
  first <- mmwr_week1_start(year)
  n_weeks <- as.integer(mmwr_week1_start(year + 1) - first) %/% 7L
  start <- first + 7L * (seq_len(n_weeks) - 1L)
  data.frame(
    mmwr_week = seq_len(n_weeks),
    mmwr_year = year,
    start = format(start, "%Y-%m-%d"),
    end = format(start + 6L, "%Y-%m-%d"),
    month = MONTH_LABELS[as.POSIXlt(start + 3L)$mon + 1L],
    stringsAsFactors = FALSE
  )
}

build_mmwr_crosswalk <- function(first_year = DEFAULT_YEARS[1],
                                 last_year = DEFAULT_YEARS[2]) {
  out <- do.call(rbind, lapply(seq(first_year, last_year), mmwr_weeks))
  rownames(out) <- NULL
  out
}

write_crosswalk <- function(df, path) {
  con <- file(path, open = "wb")  # "wb" keeps \n line endings on Windows too
  on.exit(close(con))
  lines <- c(paste(names(df), collapse = ","),
             do.call(paste, c(lapply(df, as.character), sep = ",")))
  writeLines(lines, con, sep = "\n")
}

# Print rows that differ between `old` and `new`; return the number of differences.
diff_crosswalk <- function(old, new) {
  key <- function(d) paste(d$mmwr_year, d$mmwr_week)
  as_row <- function(d, i) if (is.na(i)) "None" else
    paste(vapply(d[i, ], as.character, ""), collapse = ",")
  old_key <- key(old)
  new_key <- key(new)
  all_keys <- unique(c(old_key, new_key))
  parts <- do.call(rbind, strsplit(all_keys, " "))
  all_keys <- all_keys[order(as.integer(parts[, 1]), as.integer(parts[, 2]))]
  n <- 0L
  for (k in all_keys) {
    o <- as_row(old, match(k, old_key)[1])
    w <- as_row(new, match(k, new_key)[1])
    if (!identical(o, w)) {
      n <- n + 1L
      kk <- strsplit(k, " ")[[1]]
      cat(sprintf("%s week %s: %s -> %s\n", kk[1], kk[2], o, w))
    }
  }
  n
}

script_dir <- function() {
  arg <- grep("^--file=", commandArgs(trailingOnly = FALSE), value = TRUE)
  if (length(arg)) dirname(normalizePath(sub("^--file=", "", arg[1]))) else "scripts"
}

main <- function(args = commandArgs(trailingOnly = TRUE)) {
  years <- DEFAULT_YEARS
  out <- file.path(dirname(script_dir()), "examples-and-templates",
                   "MMWR_week_to_month_crosswalk.csv")
  check <- FALSE
  i <- 1L
  while (i <= length(args)) {
    a <- args[i]
    if (a == "--years") {
      years <- as.integer(args[i + 1:2]); i <- i + 3L
    } else if (a == "--out") {
      out <- args[i + 1L]; i <- i + 2L
    } else if (a == "--check") {
      check <- TRUE; i <- i + 1L
    } else if (a %in% c("-h", "--help")) {
      cat("Usage: Rscript scripts/build_mmwr_crosswalk.R",
          "[--years FIRST LAST] [--out PATH] [--check]\n")
      quit(status = 0)
    } else {
      stop("Unknown argument: ", a)
    }
  }
  if (anyNA(years) || length(years) != 2) stop("--years needs two years, e.g. --years 2025 2028")
  if (years[1] > years[2]) stop("FIRST must be less than or equal to LAST")

  rows <- build_mmwr_crosswalk(years[1], years[2])

  if (file.exists(out)) {
    old <- read.csv(out, colClasses = "character")
    if (check && anyDuplicated(old[c("mmwr_year", "mmwr_week")]) > 0) {
      message(out, " contains duplicate MMWR year/week rows")
      quit(status = 1)
    }
    n <- diff_crosswalk(old, rows)
    cat(sprintf("%d row(s) differ from %s\n", n, out))
    if (check) quit(status = if (n > 0) 1 else 0)
  } else if (check) {
    stop(out, " does not exist")
  }

  write_crosswalk(rows, out)
  cat(sprintf("wrote %d rows to %s\n", nrow(rows), out))
}

if (sys.nframe() == 0L) main()
