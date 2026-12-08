# MMWR month helper functions for USDiseaseTracker
#
# Source this file to get functions that convert a calendar date, or an MMWR
# week and year, to the MMWR month used by USDiseaseTracker:
#
#   source("scripts/mmwr_month_functions.R")
#   # or straight from GitHub:
#   # source("https://raw.githubusercontent.com/USDiseaseTracker/DataStandards/main/scripts/mmwr_month_functions.R")
#
#   date_to_mmwr_month("2025-05-01")          # "April"
#   mmwr_week_to_month(18, 2025)              # "April"
#   date_to_mmwr_week(as.Date("2025-05-01"))  # mmwr_year 2025, mmwr_week 18
#   mmwr_month_period(2025, "April")          # start 2025-03-30, end 2025-05-03
#
# Rules (the same ones used to build
# examples-and-templates/MMWR_week_to_month_crosswalk.csv):
#   - MMWR weeks run Sunday to Saturday. Week 1 of a year is the first week
#     with at least 4 days in that calendar year (CDC definition).
#   - MMWR month (majority of days): each week belongs to the calendar month
#     holding at least 4 of its 7 days, which is the month of the week's
#     Wednesday. Weeks are never split between months.
#   - A date's MMWR month is the MMWR month of the week it falls in, so a date
#     can belong to a different month (and MMWR year) than its calendar date.
#     For example, Saturday 2025-05-03 is in MMWR week 18 of 2025, so its MMWR
#     month is April.
#
# Month labels by default match the `mmwr_month` values in the USDT data
# dictionary: Jan, Feb, March, April, May, June, July, August, Sept, Oct,
# Nov, Dec. Use `labels = "full"`, "abb" or "number" for other forms.
#
# All functions are vectorized and use base R only.

MMWR_MONTH_LABELS <- c("Jan", "Feb", "March", "April", "May", "June",
                       "July", "August", "Sept", "Oct", "Nov", "Dec")

# Internal: turn month numbers (1-12) into the requested labels.
.mmwr_label_month <- function(m, labels = c("usdt", "full", "abb", "number")) {
  labels <- match.arg(labels)
  switch(labels,
         usdt = MMWR_MONTH_LABELS[m],
         full = month.name[m],
         abb = month.abb[m],
         number = as.integer(m))
}

# Internal: coerce input to Date; character must be YYYY-MM-DD.
.mmwr_as_date <- function(date) {
  if (inherits(date, "Date")) return(date)
  if (inherits(date, "POSIXt")) return(as.Date(format(date, "%Y-%m-%d")))
  out <- as.Date(as.character(date), format = "%Y-%m-%d")
  bad <- is.na(out) & !is.na(date)
  if (any(bad)) stop("Could not read as YYYY-MM-DD dates: ",
                     paste(utils::head(date[bad], 3), collapse = ", "))
  out
}

# Internal: Sunday on or before each date.
.mmwr_sunday <- function(date) date - as.POSIXlt(date)$wday

#' Sunday that starts MMWR week 1 of each year.
mmwr_week1_start <- function(year) {
  year <- as.integer(year)
  jan1 <- as.Date(sprintf("%04d-01-01", year))
  wday <- as.POSIXlt(jan1)$wday            # 0 = Sunday
  jan1 - wday + ifelse(wday <= 3L, 0L, 7L)  # Jan 1 on Sun-Wed: that week is week 1
}

#' Number of MMWR weeks (52 or 53) in each year.
mmwr_weeks_in_year <- function(year) {
  year <- as.integer(year)
  as.integer(mmwr_week1_start(year + 1L) - mmwr_week1_start(year)) %/% 7L
}

#' Start (Sunday) and end (Saturday) dates of MMWR weeks.
#'
#' @param week MMWR week number(s), 1-53.
#' @param year MMWR year(s). Recycled against `week`.
#' @return Data frame with mmwr_year, mmwr_week, start, end (Date).
mmwr_week_dates <- function(week, year) {
  n <- max(length(week), length(year))
  week <- rep_len(as.integer(week), n)
  year <- rep_len(as.integer(year), n)
  ok <- is.na(week) | is.na(year) | (week >= 1L & week <= mmwr_weeks_in_year(year))
  if (!all(ok)) {
    i <- which(!ok)[1]
    stop(sprintf("MMWR week %d does not exist in %d (it has %d weeks)",
                 week[i], year[i], mmwr_weeks_in_year(year[i])))
  }
  start <- mmwr_week1_start(year) + 7L * (week - 1L)
  data.frame(mmwr_year = year, mmwr_week = week,
             start = start, end = start + 6L)
}

#' MMWR year and week of calendar dates.
#'
#' @param date Date, POSIXct, or character "YYYY-MM-DD".
#' @return Data frame with mmwr_year and mmwr_week (integer).
date_to_mmwr_week <- function(date) {
  date <- .mmwr_as_date(date)
  wednesday <- .mmwr_sunday(date) + 3L
  year <- as.POSIXlt(wednesday)$year + 1900L  # week 1 is the week whose Wednesday is in the year
  week <- as.integer(wednesday - 3L - mmwr_week1_start(year)) %/% 7L + 1L
  data.frame(mmwr_year = year, mmwr_week = week)
}

#' MMWR month of MMWR weeks.
#'
#' @param week MMWR week number(s), 1-53.
#' @param year MMWR year(s). Recycled against `week`.
#' @param labels "usdt" (default; matches the USDT data dictionary),
#'   "full" (January), "abb" (Jan) or "number" (1-12).
mmwr_week_to_month <- function(week, year, labels = "usdt") {
  wk <- mmwr_week_dates(week, year)
  .mmwr_label_month(as.POSIXlt(wk$start + 3L)$mon + 1L, labels)
}

#' MMWR month of calendar dates (the month of the MMWR week each date is in).
#'
#' @param date Date, POSIXct, or character "YYYY-MM-DD".
#' @param labels See mmwr_week_to_month().
date_to_mmwr_month <- function(date, labels = "usdt") {
  date <- .mmwr_as_date(date)
  .mmwr_label_month(as.POSIXlt(.mmwr_sunday(date) + 3L)$mon + 1L, labels)
}

#' MMWR year, week and month of calendar dates, in one data frame.
#'
#' Handy for adding columns to a line list, e.g.
#'   cbind(cases, date_to_mmwr(cases$onset_date))
date_to_mmwr <- function(date, labels = "usdt") {
  date <- .mmwr_as_date(date)
  out <- date_to_mmwr_week(date)
  out$mmwr_month <- date_to_mmwr_month(date, labels)
  out
}

#' Weeks and date range that make up MMWR months.
#'
#' Useful for setting report_period_start / report_period_end on monthly rows.
#'
#' @param year MMWR year(s).
#' @param month Month as a number (1-12), a USDT label ("Sept"), a full name
#'   ("September") or an abbreviation ("Sep"). Case-insensitive. Recycled
#'   against `year`.
#' @return Data frame with mmwr_year, mmwr_month (USDT label), first_week,
#'   last_week, n_weeks, start (Sunday) and end (Saturday).
mmwr_month_period <- function(year, month) {
  n <- max(length(year), length(month))
  year <- rep_len(as.integer(year), n)
  month <- rep_len(month, n)
  m <- if (is.numeric(month)) as.integer(month) else {
    key <- tolower(trimws(month))
    out <- match(key, tolower(MMWR_MONTH_LABELS))
    out[is.na(out)] <- match(key[is.na(out)], tolower(month.name))
    out[is.na(out)] <- match(key[is.na(out)], tolower(month.abb))
    out
  }
  if (anyNA(m) || any(m < 1L | m > 12L)) {
    stop("Unrecognized month: ", paste(utils::head(month[is.na(m) | m < 1L | m > 12L], 3),
                                       collapse = ", "))
  }
  # First Wednesday on or after the 1st of the month is in that month's first
  # MMWR week; the last Wednesday on or before the month's last day is in its last.
  first_day <- as.Date(sprintf("%04d-%02d-01", year, m))
  next_first <- as.Date(sprintf("%04d-%02d-01", year + (m == 12L), m %% 12L + 1L))
  first_wed <- first_day + (3L - as.POSIXlt(first_day)$wday) %% 7L
  last_wed <- (next_first - 1L) - (as.POSIXlt(next_first - 1L)$wday - 3L) %% 7L
  start <- first_wed - 3L
  end <- last_wed + 3L
  wk <- date_to_mmwr_week(c(start, end))
  data.frame(mmwr_year = year,
             mmwr_month = MMWR_MONTH_LABELS[m],
             first_week = wk$mmwr_week[seq_len(n)],
             last_week = wk$mmwr_week[n + seq_len(n)],
             n_weeks = as.integer(end - start + 1L) %/% 7L,
             start = start, end = end)
}
