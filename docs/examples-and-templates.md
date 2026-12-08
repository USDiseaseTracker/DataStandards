# Examples & Templates

This section provides templates, examples, guidance documents and reference materials to help jurisdictions prepare and submit USDT data files.

## How to Use These Resources

The resources on this page are provided to help users prepare and submit a valid USDT data file.
-	Review the Annotated Guidance to understand USDT reporting requirements and the submission process.
-	Download the Disease Tracking Report template and example data files to understand the required data structure and format.
-	Complete the Jurisdiction Reporting Metadata Template with your jurisdiction’s information, including geographic units.
-	Utilize additional resources to ensure data matches the appropriate USDT format.
-	Validate either by uploading a file to check for errors or using the Schema Files.

## Annotated Guidance

The [Annotated Guidance](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/USDT_Annotated_Guidance_20260918.pdf) is a comprehensive onboarding and reference resource that walks jurisdictions through the USDT reporting process. It includes explanations, examples, and visual illustrations to help users understand reporting requirements, metadata configuration, data submission standards, and other key concepts needed to successfully participate in USDT. 

## Disease Tracking Report

The standard template file includes all required headers with correct field structure for submitting disease tracking data:

**📄 [disease_tracking_report_{jurisdiction}_{report_date}.csv](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/disease_tracking_report_{jurisdiction}_{report_date}.csv)**



### Example Disease Tracking Reports

The following are examples that can be used to understand the structure of compliant data and train users on data standards.

- Proper formatting for each field
- Multiple disease entries
- Different stratification levels
- Age group data
- Suppressed data handling

**📄 [disease_tracking_report_CA-SIMULATED-EXAMPLE_2026-02-09.csv](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/disease_tracking_report_CA-SIMULATED-EXAMPLE_2026-02-09.csv)**

**📄 [disease_tracking_report_WA-SIMULATED-EXAMPLE_2026-02-09.csv](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/disease_tracking_report_WA-SIMULATED-EXAMPLE_2026-02-09.csv)**

Note: These data were generated from available data at the state-level from NNDSS, with age and county counts simulated using population size to define probability sampling.

## Jurisdiction Reporting Metadata Template

Before submission of USDT data files, jurisdictions must complete the metadata template. The file provides information on reporting practices, geographic structures, suppression policies, and points of contact that are necessary for interpreting and validating submitted data.
Updated metadata files should be submitted each time there is a change in the jurisdiction’s data submission.
The template for submitting required metadata about your jurisdiction's data:

**📄 [disease-tracking-metadata-{jurisdiction}.yaml](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/disease-tracking-metadata-{jurisdiction}.yaml)**

This template includes:

- Date classification method (CCCD or custom hierarchy)
- Geographic units and their relationships
- Data suppression policies and rules
- Contact information for technical and data quality questions

When using this template, rename it with your jurisdiction's two-letter abbreviation (e.g., `disease-tracking-metadata-WA.yaml`).

### Supporting Guidance

The [metadata guidance](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/Metadata_Guidance_20261123.pdf) provides detailed instructions for completing the jurisdiction reporting metadata YAML file used by USDT. It explains how to:
-	Document reporting practices and frequency
-	Detail which diseases are included in your data file
-	Define your geographic reporting structures
-	Describe your data suppression and data lag policies
-	Designate jurisdictional contacts

## Schema Files

A schema is used to define the structure of a valid, correctly formatted file by stating certain characteristics of the data elements within it. Use of a schema can help identify data formatting issues that need to be addressed prior to submission.

### YAML Schema

The formal YAML schema defining the data structure:

**📄 [data_reporting_schema.yaml](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/data_reporting_schema.yaml)**

Use this schema for:

- Automated validation
- Integration with validation tools
- Understanding field relationships
- Building your own tools

### Python Schema

The Python Pydantic schema used for validation:

**📄 [data_reporting_schema.py](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/data_reporting_schema.py)**

This schema includes:

- Field definitions with types
- Validation logic
- Custom validators
- Helper functions

## Reference Materials

### Data Dictionary

The comprehensive data dictionary defines all fields and their valid values:

**📄 [disease_tracking_data_dictionary.csv](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/disease_tracking_data_dictionary.csv)**

The data dictionary includes:

- Field names and descriptions
- Data types and formats
- Valid values for each field
- Required vs. optional fields
- Validation rules


### MMWR Week Crosswalk

!!! note "Updated in Version 2.0.5 (2026-12-08)"

    - 2025 MMWR week 18 (April 27 to May 3) is now assigned to **April**; it was listed as May. This error was not reflected in the USDT dashboard or aggregated data. If you built April or May 2025 monthly totals from an earlier copy of this file, re-derive them.
    - The crosswalk now covers MMWR years 2025 through 2028.
    - New: the week-to-month rule is documented below, with Python and R build scripts and R functions for converting dates or MMWR weeks to MMWR months.

A reference table mapping MMWR weeks to calendar months:

**📄 [MMWR_week_to_month_crosswalk.csv](https://github.com/USDiseaseTracker/DataStandards/blob/main/examples-and-templates/MMWR_week_to_month_crosswalk.csv)**

This crosswalk helps you:

- Convert between MMWR weeks and calendar dates
- Understand week boundaries (Sunday to Saturday)
- Plan your reporting schedule

It covers MMWR years 2025 through 2028 (2025 has 53 weeks; 2026, 2027 and 2028 have 52). Columns: `mmwr_week`, `mmwr_year`, `start` (Sunday), `end` (Saturday), `month`. Month labels match the `mmwr_month` values used in USDT data: Jan, Feb, March, April, May, June, July, August, Sept, Oct, Nov, Dec.

#### How weeks are assigned to months

CDC no longer publishes an MMWR week-to-month crosswalk. For the US Disease Tracker, we produce this crosswalk using a **majority-of-days** rule:

- **MMWR weeks** (CDC definition) run Sunday to Saturday. Week 1 is the first week with at least 4 days in the calendar year, so a year has 52 or 53 weeks.
- **Month assignment:** each MMWR week belongs to the calendar month that holds at least 4 of its 7 days. That is always the month containing the week's **Wednesday** (`start + 3 days`).
- Weeks are never split between months, so every month has 4 or 5 weeks. Monthly counts are the sum of the weekly counts for the weeks assigned to that month.
- Week 1 always falls in January and the last week (52 or 53) always falls in December, so MMWR months never cross MMWR years.

For example, 2025 week 18 (April 27 to May 3) has 4 days in April and 3 in May, so it is counted in **April**.

About one week in five spans two calendar months; for those weeks the monthly totals include a few days from the neighboring month.

The CSV is generated by [`scripts/build_mmwr_crosswalk.py`](https://github.com/USDiseaseTracker/DataStandards/blob/main/scripts/build_mmwr_crosswalk.py) (Python) or [`scripts/build_mmwr_crosswalk.R`](https://github.com/USDiseaseTracker/DataStandards/blob/main/scripts/build_mmwr_crosswalk.R) (R, base R only). Both scripts give identical output. To add years or check the file against the rule:

```bash
python3 scripts/build_mmwr_crosswalk.py --years 2025 2030
python3 scripts/build_mmwr_crosswalk.py --check
```

```bash
Rscript scripts/build_mmwr_crosswalk.R --years 2025 2030
Rscript scripts/build_mmwr_crosswalk.R --check
```

In an R session, `source("scripts/build_mmwr_crosswalk.R")` defines `build_mmwr_crosswalk(first_year, last_year)`, which returns the crosswalk as a data frame without writing a file.

#### Converting dates and weeks to MMWR month in R

[`scripts/mmwr_month_functions.R`](https://github.com/USDiseaseTracker/DataStandards/blob/main/scripts/mmwr_month_functions.R) has base-R functions that apply the same rules to your own data. You don't need the CSV to use them. All of them are vectorized:

```r
source("https://raw.githubusercontent.com/USDiseaseTracker/DataStandards/main/scripts/mmwr_month_functions.R")

date_to_mmwr_month("2025-05-01")          # "April"
mmwr_week_to_month(18, 2025)              # "April"
date_to_mmwr(c("2025-05-01", "2025-05-04"))
#>   mmwr_year mmwr_week mmwr_month
#> 1      2025        18      April
#> 2      2025        19        May
mmwr_month_period(2025, "April")          # weeks 14-18, 2025-03-30 to 2025-05-03
```

| Function | Returns |
|---|---|
| `date_to_mmwr_month(date)` | MMWR month of each date (the month of the MMWR week the date falls in) |
| `mmwr_week_to_month(week, year)` | MMWR month of each MMWR week |
| `date_to_mmwr_week(date)` | Data frame of `mmwr_year`, `mmwr_week` |
| `date_to_mmwr(date)` | Data frame of `mmwr_year`, `mmwr_week`, `mmwr_month` |
| `mmwr_week_dates(week, year)` | Start (Sunday) and end (Saturday) of each MMWR week |
| `mmwr_month_period(year, month)` | First and last week, number of weeks, and start/end dates of an MMWR month, for `report_period_start` / `report_period_end` |
| `mmwr_week1_start(year)`, `mmwr_weeks_in_year(year)` | Start of week 1; 52 or 53 |

Month labels default to the USDT values (`"Sept"`, `"March"`, ...). Pass `labels = "full"`, `"abb"` or `"number"` for other forms. A date's MMWR month can differ from its calendar month near month boundaries. For example, Saturday 2025-05-03 is in MMWR week 18, so its MMWR month is April.

Sources: [CDC MMWR week log 2025-2026](https://ndc.services.cdc.gov/wp-content/uploads/MMWR-Week-Log-2025-2026.pdf); CDC NNDSS MMWR week definitions.


## Related Guides

- [Data Technical Specifications](guides/data-technical-specs.md) - Detailed field requirements
- [Data Submission Guide](guides/data-submission-guide.md) - Submission process
- [Validation Rules](guides/validation.md) - Validation requirements
- [Data Standards Tool](data-standards-tool.md) - Interactive tool

---
