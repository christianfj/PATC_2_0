# Starts the app inside the container and first prints the versions it runs with.
suppressPackageStartupMessages({ library(shiny); library(ggvis); library(DT) })
setwd("/app")
cat(sprintf("PATC app %s (commit %s) | R %s | shiny %s | PATC program compiled with Free Pascal 3.2.2\n",
            Sys.getenv("PATC_APP_VERSION"), substr(Sys.getenv("PATC_APP_COMMIT"), 1, 9), getRversion(), packageVersion("shiny")))
runApp("/app", host = "0.0.0.0", port = 3838, launch.browser = FALSE)
