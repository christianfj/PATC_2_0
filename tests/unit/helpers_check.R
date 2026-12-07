#!/usr/bin/env Rscript
# Checks of the helper functions in R/helpers.R and of the input checks in PATC/patc.sh.
#   usage: Rscript tests/unit/helpers_check.R <app folder, default /app>
args <- commandArgs(trailingOnly = TRUE); app <- if (length(args)) args[1] else "/app"
suppressPackageStartupMessages(library(Biostrings))
source(file.path(app, "R", "helpers.R"))
fails <- 0
check <- function(ok, what) { cat(if (ok) "ok   " else "FAIL ", what, "\n", sep = ""); if (!ok) fails <<- fails + 1 }

## valid_threshold: plain numbers pass, everything else is refused
check(identical(valid_threshold(60L), 60L) && identical(valid_threshold("55"), 55L) && identical(valid_threshold(5), 5L), "thresholds 60, '55', 5 accepted")
for (bad in list("60; touch /tmp/x", "60 && id", "$(id)", "`id`", "-5", "0", "100", "1e2", "6 0", "", NA, NULL, c(60, 70), "60\n", 60.5))
  check(is.null(valid_threshold(bad)), paste("refused:", deparse(bad)))

## count_pasted_bases
check(count_pasted_bases(">name with spaces\nACGT ACGT\n\nAC\n") == 10, "header and white space are not counted")
check(count_pasted_bases(strrep("A", 50000)) == 50000, "50,000 bases counted")

## pair_distance_table equals table(dist()) in values, names and the way the app uses it
ref <- function(starts) table(dist(starts))
same <- function(starts) { a <- ref(starts); b <- pair_distance_table(starts)
  identical(as.integer(a), as.integer(b)) && identical(names(a), names(b)) }
set.seed(2026)
cases <- 0; allsame <- TRUE
for (i in 1:60) {
  len <- sample(c(5, 40, 300, 3000, 9000), 1); at <- runif(1, .3, 1)
  s <- DNAString(paste(sample(c("A", "T", "C", "G"), len, TRUE, prob = c(at/2, at/2, (1-at)/2 + 1e-9, (1-at)/2 + 1e-9)), collapse = ""))
  st <- start(matchPattern("WWWW", s, fixed = FALSE)); if (length(st) < 2) next
  cases <- cases + 1; if (!same(st)) allsame <- FALSE
}
check(allsame, paste("pair_distance_table == table(dist()) on", cases, "random sequences"))
for (f in c("Demo.fasta", "Demo2.fasta")) {
  l <- readLines(file.path(app, "PATC", f)); l <- l[!grepl(">", l)]
  st <- start(matchPattern("WWWW", DNAString(toupper(paste(l, collapse = ""))), fixed = FALSE))
  check(same(st), paste("pair_distance_table == table(dist()) on", f, "(", length(st), "positions)"))
  # the periodicity the app reports must not change either (higfft is defined in server.R; rebuilt here)
  hf <- function(x) { spect <- spectrum(x, plot = FALSE); period <- seq(2, 20, .5)
    period[which.max(spect$spec[sapply(1/period, function(fr) which.min(abs(fr - spect$freq)))])] }
  check(identical(hf(ref(st)), hf(pair_distance_table(st))), paste("same periodicity for", f, "=", hf(pair_distance_table(st))))
}
check(length(pair_distance_table(10L)) == 0 && length(pair_distance_table(integer(0))) == 0, "fewer than two positions give an empty result")
## the case that needed 10 GB with dist(): 50 kb of pure A/T, now computed in a moment
set.seed(1); at <- DNAString(paste(sample(c("A", "T"), 50000, TRUE), collapse = ""))
st <- start(matchPattern("WWWW", at, fixed = FALSE)); t0 <- Sys.time(); r <- pair_distance_table(st)
check(length(st) > 49000 && sum(as.numeric(r)) == length(st) * (length(st) - 1) / 2, sprintf("50 kb of pure A/T: %d positions, all %.2e pairs counted in %.1f s", length(st), length(st)*(length(st)-1)/2, as.numeric(Sys.time() - t0, units = "secs")))

## patc.sh refuses anything but plain values (nothing must run)
work <- tempfile(); dir.create(file.path(work, "PATC", "users", "x"), recursive = TRUE)
file.copy(file.path(app, "PATC", "patc.sh"), file.path(work, "PATC")); old <- setwd(work)
marker <- file.path(work, "PWNED")
for (a in list(c("x", paste0("60; touch ", marker), "B", "1"), c("x", "60", "B; touch PWNED", "1"), c("x", "60", "B", "1; touch PWNED"), c("x; touch PWNED", "60", "B", "1"), c("../x", "60", "B", "1")))
  { system2("sh", c("PATC/patc.sh", shQuote(a)), stdout = FALSE, stderr = FALSE); check(!file.exists(marker) && !file.exists("PWNED"), paste("patc.sh refuses:", paste(a, collapse = " | "))) }
setwd(old)
if (fails) { cat("FAILED:", fails, "check(s)\n"); quit(status = 1) } else cat("OK: all helper checks passed.\n")
