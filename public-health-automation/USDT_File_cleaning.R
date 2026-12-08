# This script is designed to create a dataset for the disease tracking report for measles, meningococcus, and pertussis
#Last updated: 2026-11-24
#v3 update to meningococcus code so ACWY is separated out appropriately.
#v4 was updated to include changing character date to date and including 4 year olds in 1-4 category
#V5 updated code for age days; forced on case matching
#V6 data_error_log file created and includes: out-of-age for peds flu and hep B peri, missing episode date; updated data suppression to work for multiple diseases;
#V6.1 county suppression (Suppression tab) now applied to every disease; an empty Suppression tab no longer stops the script; install.packages() installs every package
#########################################PRE-STEP##################################################################
'Ensure the following packages are installed on your local machine. This only needs to 
occur once'
install.packages(c("tidyverse", "svDialogs", "readr", "MMWRweek","lubridate", "readxl","plyr","dplyr", "sqldf"))
#######################################Start Here##################################################################
#To un/comment out, highlight selected code sections and then: ctrl+Shift+c
#### Open R Libraries ####
{
{library(readr)
library(tidyverse)
library(MMWRweek)
library(lubridate)
library(svDialogs)
library(readxl)
library(plyr)
library(dplyr)
library(sqldf)
}

#### Input File ####

  #Select input file
input.filepath <- dlg_open(title = "Select your input file")$res

  #import file to 'df' into the system. there is NO CODE for if the tab in an excel is not the first tab.
if (grepl("\\.csv$", input.filepath, ignore.case = TRUE)) {
  df <- read_csv(input.filepath)
  
} else if (grepl("\\.xlsx$", input.filepath, ignore.case = TRUE)) {
  df <- read_excel(input.filepath)
  
} else {
  stop("File must be .csv or .xlsx")
}

#Initial Data cleaning---------------------------------------------------------
# 1. Import mapping file
{metadata <- dlg_open(title = "Select the metadata file")$res
  Variables <-read_excel(metadata, sheet = "Variables")
  Disease.Name <- read_excel(metadata, sheet = "disease_name")
  Geo.name <- read_excel(metadata, sheet = "geo")
  Suppression <- read_excel(metadata, sheet = "Suppression")
  default <- read_excel(metadata, sheet = "default")
  jx <- tolower(default$Input[
      default$USDTField=="reporting_jurisdiction"
        ])
  # Suppression rules (V6.1). Give the columns fixed types so an empty Suppression tab still works,
  # and keep the strictest threshold if a disease is listed more than once for the same geo_unit.
  Suppression <- data.frame(
      Disease = tolower(trimws(as.character(Suppression$Disease))),
      geo_unit = tolower(trimws(as.character(Suppression$geo_unit))),
      suppress_below = suppressWarnings(as.numeric(Suppression$count)),
      stringsAsFactors = FALSE)
  Suppression <- Suppression[!is.na(Suppression$Disease) & !is.na(Suppression$suppress_below), ]
  Suppression <- Suppression %>%
    dplyr::group_by(Disease, geo_unit) %>%
    dplyr::summarise(suppress_below = max(suppress_below), .groups = "drop") %>%
    as.data.frame()
}

# County suppression (V6.1): for each disease, county rows with a count below the Suppression tab
# threshold get geo_name = "unspecified", then rows are re-totaled so each county/unspecified row is unique.
# dplyr:: is written out because plyr (loaded after dplyr) masks mutate() and summarise().
suppress_counties <- function(county_dat) {
  county_dat %>%
    dplyr::left_join(Suppression, by = c("disease_name" = "Disease", "geo_unit" = "geo_unit")) %>%
    dplyr::mutate(geo_name = ifelse(!is.na(suppress_below) & count < suppress_below,
                                    "unspecified", geo_name)) %>%
    dplyr::select(-suppress_below) %>%
    dplyr::group_by(dplyr::across(-count)) %>%
    dplyr::summarise(count = sum(count), .groups = "drop") %>%
    as.data.frame()
}
# 2. Modify field names to standard USDT names
name_map<- match(names(df), Variables$EDSS_name)
names(df)[!is.na(name_map)]<- Variables$USDTField[name_map[!is.na(name_map)]]
if(is.character(df$`Episode date`)==TRUE) {
  df$`Episode date`<- as.Date(df$`Episode date`, format = "%m/%d/%Y")
}

# 3. Review for missing episode date, if blank, NA,then popup warning and also remove from file to create error log file.
data_error_log <- NULL #v6
data_error_log <-   subset(df,is.na(`Episode date`) | `Episode date` == "" ) %>%
  mutate( error_filed = "event_date",
          warning_message = "WARNING: event date is either invalid or blank"
  )
if (nrow(data_error_log)!=0){ 
  dlg_message(message = "WARNING: at least one row contains missing event date. Correct input file and run again.", "ok")$res
  df <-subset(df,!is.na(`Episode date`) | `Episode date` != "" )
  view(data_error_log)
}

# 4. Add MMWR start and end date for each row

df <- df %>%
  mutate(year = MMWRweek::MMWRweek(`Episode date`)$MMWRyear,
         week = MMWRweek::MMWRweek(`Episode date`)$MMWRweek) %>%
  mutate(report_period_end = MMWRweek::MMWRweek2Date(year, week, 7)) %>%
  mutate(report_period_start = report_period_end - days(6))

# 5. Update disease name
df <- merge(df, Disease.Name, by.x = "disease_names", by.y = "EDSS_name", all.x = TRUE)
df$count <-1

# 6. add age groups; validate appropriate age group use
df <- df %>%
    mutate(
      age_in_years = case_when(
          toupper(age_unit) =="YEARS"  ~age,
          toupper(age_unit) == "MONTHS" ~age /12,
          toupper(age_unit) =="DAYS" ~ age/365,
          TRUE ~ NA_real_))

df <- df %>%
    mutate(
      age_group = case_when(
    age_in_years <1 ~"<1 y",
    age_in_years > .99 & age_in_years <5 ~"1-4 y",
    age_in_years > 4 & age_in_years <12 ~"5-11 y",
    age_in_years > 11 & age_in_years <19 ~"12-18 y",
    age_in_years > 18 & age_in_years <23 ~"19-22 y",
    age_in_years > 22 & age_in_years <45 ~ "23-44 y",
    age_in_years > 44 & age_in_years <65 ~"45-64 y",
    age_in_years > 64  ~">=65 y",
    is.na(age_in_years) == TRUE ~"unknown"
      ) 
    )
#For Hepatitis B perinatal age >2; provide a warning message and remove the the row to data_error_log (V6)
if(any(df$disease_names=="perinatal hepatitis b", na.rm = TRUE)){
  df1 <-   subset(df,disease_names =="perinatal hepatitis b" & age_in_years >2, select = 1:9 ) %>%
    mutate( error_filed = "Valid Age- Hepatitis B",
            warning_message = "WARNING: The patient's age is > 2 year")
  if (nrow(df1)!=0){ 
    dlg_message(message = "WARNING: at least one row contains cases that should not be reported due to age.", "ok")$res
    df1 <- df1 %>%
        relocate(disease_names, .after = 2)
    data_error_log <- rbind(data_error_log, df1)
    df <-subset(df,disease_names =="perinatal hepatitis b" & age_in_years <2 | disease_names !="perinatal hepatitis b")
    rm(df1)
    view(data_error_log)
  }
}
#For pediatric Flu mortality where age >18; provide a warning message and remove the the row to data_error_log (V6)
if(any(df$disease_names=="pediatric flu mortality", na.rm = TRUE)){
  df1 <-   subset(df,disease_names =="pediatric flu mortality" & age_in_years >18, select = 1:9 ) %>%
    mutate( error_filed = "Valid Age- pediatric Flu moratlity",
            warning_message = "WARNING: The patient's age is > 18 year")
  if (nrow(df1)!=0){ 
    dlg_message(message = "WARNING: at least one row contains cases that should not be reported due to age.", "ok")$res
    df1 <- df1 %>%
      relocate(disease_names, .after = 2)
    data_error_log <- rbind(data_error_log, df1)
    df <-subset(df,disease_names =="pediatric flu mortality" & age_in_years <18 | disease_names !="pediatric flu mortality")
    rm(df1)
    view(data_error_log)
  }
}
# 7. Add additional values
{
df$date_type <-default$Input[
  default$USDTField=="date_type"
  ]
df$time_unit <-default$Input[
  default$USDTField=="time_unit"
]
df$outcome <- "cases"
#create blank dataframe, final, for output
final <-NULL
}
# MEASLES DATA ------------------------------------------------------------
  #Code only runs if original file has measles cases in it.
if(any(df$disease_name=="measles", na.rm = TRUE)){
  measles_dat <- subset(df, df$disease_name=="measles",
                        select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state", 
                                   "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM measles_dat md
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
  measles_dat_weekly <-sqldf(group_string) 
  #County suppression
  measles_dat_weekly <- suppress_counties(measles_dat_weekly)
  
  #Create age group totals
  {group_string <-"SELECT report_period_start,report_period_end,  date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM measles_dat md
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
  
  #combine measles data and add to final data frame
  Measles_final <-rbind(sqldf(group_string), measles_dat_weekly)
  final <- rbind(final, Measles_final)
  rm(measles_dat, measles_dat_weekly)
  }
}
# Pertussis DATA ---------------------------------------
  #Code only runs if original file has measles cases in it.
if(any(df$disease_name=="pertussis", na.rm = TRUE)){
  pertussis_dat <- subset(df, df$disease_name=="pertussis",
                          select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state", 
                                     "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM pertussis_dat pert
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
  pertussis_dat_weekly <-sqldf(group_string) 
  #County suppression
  pertussis_dat_weekly <- suppress_counties(pertussis_dat_weekly)
  
  #Create age group totals
  group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM pertussis_dat pert
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
  
  #combine pertussis data and add to final data frame
  pertussis_final <-rbind(sqldf(group_string),pertussis_dat_weekly)
  final <- rbind(final, pertussis_final)#v6
  rm(pertussis_dat, pertussis_dat_weekly)
  }
}
# meningococcus DATA ---------------------------------------
 #Code only runs if original file has meningococcus cases in it.
if(any(df$disease_name=="meningococcus", na.rm = TRUE)){
  meningococcus_dat <- subset(df, df$disease_name=="meningococcus",
                              select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state", 
                                         "geo_name", "age_group","disease_subtype", "confirmation_status", "outcome","count"))
  
  #create County data
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM meningococcus_dat 
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
  meningococcus_dat_weekly <-sqldf(group_string) 
    
  #County Suppression
    meningococcus_dat_weekly <- suppress_counties(meningococcus_dat_weekly)
  
  #Create age group totals
  group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM meningococcus_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
  meningococcus_dat_weekly<-rbind(sqldf(group_string),meningococcus_dat_weekly)
  
  #Create Subtype totals
  meningococcus_dat <- meningococcus_dat %>%
  mutate(disease_subtype1 = case_when(
    grepl("SEROGROUP B", toupper(disease_subtype)) ~ "B",
    grepl("SEROGROUP A", toupper(disease_subtype)) ~ "A",
    grepl("SEROGROUP Y", toupper(disease_subtype)) ~ "Y",
    grepl("SEROGROUP C", toupper(disease_subtype))~ "C",
    grepl("SEROGROUP W", toupper(disease_subtype))~ "W",
    grepl("Unknown|Other", disease_subtype) ~ "unknown",
    grepl("NON-GROUPABLE", toupper(disease_subtype)) ~ "nongroupable",
    grepl("UNABLE", toupper(disease_subtype)) ~ "nongroupable",
    TRUE ~ "unknown"
  ))
  group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, 'total' AS age_group
  , disease_subtype1 AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM meningococcus_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, disease_subtype1, confirmation_status"
  
  #combine meningococcus data and add to final data frame
  meningococcus_final<-rbind(sqldf(group_string),meningococcus_dat_weekly) #v6
  final <- rbind(final, meningococcus_final)#v6
  rm(meningococcus_dat, meningococcus_dat_weekly) #v6
  }
}
# Pediatric Flu Mortality DATA ---------------------------------------
  #Code only runs if original file has meningococcus cases in it.
if(any(df$disease_name=="pediatric flu mortality", na.rm = TRUE)){
  ped_flu_dat <- subset(df, df$disease_name=="pediatric flu mortality",
                          select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                                     "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM ped_flu_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
    ped_flu_dat_weekly <-sqldf(group_string)
    #County suppression
    ped_flu_dat_weekly <- suppress_counties(ped_flu_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM ped_flu_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
    
    #combine peds flu data and add to final data frame
    ped_flu_final <-rbind(sqldf(group_string),ped_flu_dat_weekly)
    final <- rbind(final, ped_flu_final)#v6
    rm(ped_flu_dat, ped_flu_dat_weekly)
  }
}
# varicella DATA ---------------------------------------
#Code only runs if original file has varicella cases in it.
if(any(df$disease_name=="varicella", na.rm = TRUE)){
  varicella_dat <- subset(df, df$disease_name=="varicella",
                     select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                                "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM varicella_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
    varicella_dat_weekly <-sqldf(group_string)
    #County suppression
    varicella_dat_weekly <- suppress_counties(varicella_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM varicella_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
    
    #combine varicella data and add to final data frame
   varicella_final <-rbind(sqldf(group_string),varicella_dat_weekly)
   final <- rbind(final, varicella_final)#v6
   rm(varicella_dat, varicella_dat_weekly)
  }
}
# # mpox DATA ---------------------------------------
#Code only runs if original file has mpox cases in it.
if(any(df$disease_name=="mpox", na.rm = TRUE)){
  mpox_dat <- subset(df, df$disease_name=="mpox",
                      select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                                 "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM mpox_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
    mpox_dat_weekly <-sqldf(group_string)
    #County suppression
    mpox_dat_weekly <- suppress_counties(mpox_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM mpox_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
  
  #combine mpox data and add to final data frame
  mpox_final <-rbind(sqldf(group_string),mpox_dat_weekly)
  final <- rbind(final, mpox_final)#v6
  rm(mpox_dat, mpox_dat_weekly)
  }
}
# Mumps DATA ---------------------------------------
#Code only runs if original file has mumps cases in it.
if(any(df$disease_name=="mumps", na.rm = TRUE)){
  mumps_dat <- subset(df, df$disease_name=="mumps",
                         select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                                    "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM mumps_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
   mumps_dat_weekly <-sqldf(group_string)
   #County suppression
   mumps_dat_weekly <- suppress_counties(mumps_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM mumps_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
  
    #combine mumps data and add to final data frame
    mumps_final <-rbind(sqldf(group_string),mumps_dat_weekly)
    final <- rbind(final, mumps_final)#v6
    rm(mumps_dat, mumps_dat_weekly)
  }
}
# # Hep A DATA ---------------------------------------
#Code only runs if original file has Hep A cases in it.
if(any(df$disease_name=="hepatitis a", na.rm = TRUE)){
  HAV_dat <- subset(df, df$disease_name=="hepatitis a",
                          select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                                     "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM HAV_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
    HAV_dat_weekly <-sqldf(group_string)
    #County suppression
    HAV_dat_weekly <- suppress_counties(HAV_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM HAV_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
    
    #combine Hep A data and add to final data frame
    HAV_final <-rbind(sqldf(group_string),HAV_dat_weekly)
    final <- rbind(final, HAV_final)#v6
    rm(HAV_dat, HAV_dat_weekly)
  }
}
# # Hep b, acute DATA ---------------------------------------
#Code only runs if original file has Hpe B cases in it.
  if(any(df$disease_name=="acute hepatitis b", na.rm = TRUE)){
  HBV_dat <- subset(df, df$disease_name=="acute hepatitis b",
                    select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                               "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM HBV_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
    HBV_dat_weekly <-sqldf(group_string)
    #County suppression
    HBV_dat_weekly <- suppress_counties(HBV_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM HBV_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
    
    #combine Hep B data and add to final data frame
    HBV_final <-rbind(sqldf(group_string),HBV_dat_weekly)
    final <- rbind(final, HBV_final)#v6
    rm(HBV_dat, HBV_dat_weekly)
  }
  }
# Hep b, perinatal DATA ---------------------------------------
#Code only runs if original file has Hep B perinatal cases in it.
if(any(df$disease_name=="perinatal hepatitis b", na.rm = TRUE)){
  HBV_peri_dat <- subset(df, df$disease_name=="perinatal hepatitis b",
                    select = c("report_period_start", "report_period_end", "date_type","time_unit", "disease_name", "state",
                               "geo_name", "age_group", "confirmation_status", "outcome","count"))
  
  #Create county totals
  {group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'county' AS geo_unit, geo_name, 'total' AS age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM HBV_peri_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, geo_name, confirmation_status"
    HBV_peri_dat_weekly <-sqldf(group_string)
    #County suppression
    HBV_peri_dat_weekly <- suppress_counties(HBV_peri_dat_weekly)
  
    #Create age group totals
    group_string <-"SELECT report_period_start,report_period_end, date_type
  , time_unit, disease_name,state AS reporting_jurisdiction,state, 'state' AS geo_unit, state AS geo_name, age_group
  , 'total' AS disease_subtype, confirmation_status, outcome, sum(count) AS count
  FROM HBV_peri_dat
  WHERE 1=1
  GROUP BY report_period_start,report_period_end, disease_name,state, age_group, confirmation_status"
    
    #combine hep B perinatal data and add to final data frame
    HBV_peri_final <-rbind(sqldf(group_string),HBV_peri_dat_weekly)
    final <- rbind(final, HBV_peri_final)#v6
    rm(HBV_peri_dat, HBV_peri_dat_weekly)
  }
}
##order by date
final <-final[order(final$report_period_start),]

#Generates the output file name and location
{ Output <-paste("disease_tracking_report_", jx, "_",Sys.Date(), ".csv", sep = "")
  #Select output file path and name  
  output.dir <- paste0(dlg_dir(title = "Select the folder where the file should output")$res, "/")
  usdt_Output<- paste(output.dir,Output, sep = "")
  
  for(i in dlg_message(message = paste0("Is this the file name you want to use: ", Output), "yesno")$res){
    if (i=="yes") usdt_Output
    else if (i=="no") {Output<-dlg_input(message = "Enter desired file name (with file extension)", default=Output)$res
    usdt_Output<- paste(output.dir,Output, sep = "")} 
  }
  csvFileName<- paste(output.dir,Output, sep = "")
  write.csv(final, file =csvFileName, na= "", row.names = FALSE)
}
}
####End####
