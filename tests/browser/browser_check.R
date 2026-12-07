#!/usr/bin/env Rscript
# Uses the running PATC app in a real (headless) Chrome, the way a person does: pastes a sequence, calculates PATCs, uploads a FASTA
# file, looks at the Interactive, Software and About tabs, and saves screenshots. Needs the R package chromote and Google Chrome.
# Usage:  Rscript tests/browser/browser_check.R http://localhost:3838 /path/to/screenshots [repository folder with PATC/Demo.fasta]
args <- commandArgs(trailingOnly = TRUE)
url <- if (length(args) >= 1) args[1] else "http://localhost:3838"
out <- if (length(args) >= 2) args[2] else tempdir()
repo <- normalizePath(if (length(args) >= 3) args[3] else ".")
dir.create(out, showWarnings = FALSE, recursive = TRUE)
suppressPackageStartupMessages(library(chromote))
b <- ChromoteSession$new(width = 1300, height = 1000)
errors <- character(0)
invisible(b$Runtime$enable())
b$Runtime$exceptionThrown(function(x) errors <<- c(errors, x$exceptionDetails$text))
ev <- function(js) b$Runtime$evaluate(js, returnByValue = TRUE)$result$value
wait_for <- function(js, what, timeout = 60) {
  t0 <- Sys.time()
  while (!isTRUE(ev(js))) { if (as.numeric(Sys.time() - t0, units = "secs") > timeout) stop("timed out waiting for ", what); Sys.sleep(0.5) }
}
ok <- TRUE
check <- function(cond, msg) { cond <- isTRUE(cond); ok <<- ok && cond; cat(if (cond) "PASS  " else "FAIL  ", msg, "\n", sep = "") }
click_tab <- function(value) { invisible(ev(sprintf("document.querySelector('a[data-value=\"%s\"]').click(); true", value))); Sys.sleep(1) }
shot <- function(name) invisible(b$screenshot(file.path(out, name)))

invisible(b$Page$navigate(url)); invisible(b$Page$loadEventFired())
wait_for("typeof Shiny !== 'undefined' && Shiny.shinyapp && Shiny.shinyapp.isConnected()", "the app to connect")
check(ev("document.title") == "PATCs app", paste0("page title is 'PATCs app' (", ev("document.title"), ")"))
check(!isTRUE(ev("!!document.querySelector('script[src*=googletagmanager]')")), "no Google Analytics script on the page")
check(!isTRUE(ev("Array.from(document.querySelectorAll('a[data-value]')).some(a => /genome browser/i.test(a.innerText))")), "no Genome Browser tab")
tabs <- ev("Array.from(document.querySelectorAll('ul.navbar-nav a[data-value]')).map(a => a.innerText.trim()).join(', ')")
check(identical(tabs, "Analysis, Interactive, Background, Software, About"), paste0("tabs: ", tabs))

# 1. Analysis, pasted sequence (the demo gene smu-1, 8,250 bases); defaults: threshold 60, balanced algorithm
demo <- paste(readLines(file.path(repo, "PATC/Demo.fasta")), collapse = "\n")
js_demo <- jsonlite::toJSON(demo, auto_unbox = TRUE)
invisible(ev(sprintf("var t = %s; $('#text').val(t); Shiny.setInputValue('text', t); true", js_demo))); Sys.sleep(1)
invisible(ev("$('#action2').click(); true"))
wait_for("!!document.querySelector('#table2 table tbody tr td')", "the PATC table")
row <- ev("Array.from(document.querySelectorAll('#table2 tbody tr')).map(r => Array.from(r.cells).map(c => c.innerText.trim()).join(' | ')).join('\\n')")
cat(row, "\n")
check(grepl("smu-1_unspliced", row) && grepl("8250", row) && grepl("3776", row), "pasted sequence: smu-1_unspliced, 8250 bases, 3776 phased bases (as in the reference)")
wait_for("!!document.querySelector('#plot2 img') && !!document.querySelector('#plot3 img')", "the two plots")
check(TRUE, "the two plots are drawn")
wait_for("document.querySelector('#inc') && document.querySelector('#inc').innerText.length > 100", "the colored sequence")
check(grepl("AT phasing of DNA input", ev("document.querySelector('#inc').innerText")), "the colored sequence (AT phasing of DNA input) is shown")
shot("1_analysis_pasted.png")

# 1b. A pasted sequence over the 50 Kb limit is refused by the server (the browser does not enforce it); a bad threshold too
invisible(ev("var t = '>long\\n' + 'ACGT'.repeat(15000); $('#text').val(t); Shiny.setInputValue('text', t); true")); Sys.sleep(1)
invisible(ev("$('#action2').click(); true")); Sys.sleep(3)
check(grepl("longer than 50 Kb", ev("document.querySelector('#shiny-notification-panel').innerText")), "a pasted sequence of 60,000 bases is refused with a message")
check(grepl("3776", ev("document.querySelector('#table2').innerText")), "the result of the previous sequence is still shown")
invisible(ev("Shiny.setInputValue('text', '>x\\nACGTACGTAAAATTTT'); Shiny.setInputValue('thres', '60; touch /tmp/PWNED'); $('#action2').click(); true")); Sys.sleep(3)
check(grepl("whole number", ev("document.querySelector('#shiny-notification-panel').innerText")), "a threshold that is not a number is refused with a message")
invisible(ev("Shiny.setInputValue('thres', 60); true"))

# 2. Analysis, FASTA file upload (the second demo file)
invisible(ev("Array.from(document.querySelectorAll('a')).find(a => a.innerText.trim() == 'Fasta Input').click(); true")); Sys.sleep(1)
root <- b$DOM$getDocument()$root$nodeId
nid <- b$DOM$querySelector(nodeId = root, selector = "#file")$nodeId
invisible(b$DOM$setFileInputFiles(files = list(file.path(repo, "PATC/Demo2.fasta")), nodeId = nid))
wait_for("document.querySelector('#file_progress') && document.querySelector('#file_progress').classList.contains('progress') && document.querySelector('#file_progress').innerText.indexOf('Upload complete') >= 0", "the upload")
invisible(ev("$('#action1').click(); true"))
wait_for("!!document.querySelector('#table1 table tbody tr td')", "the PATC table of the uploaded file")
row1 <- ev("Array.from(document.querySelectorAll('#table1 tbody tr')).map(r => Array.from(r.cells).map(c => c.innerText.trim()).join(' | ')).join('\\n')")
cat(row1, "\n")
check(grepl("smu-1_unspliced", row1) && grepl("3776", row1), "uploaded FASTA file: the same result")
shot("2_analysis_fasta.png")

# 3. Interactive tab (pre-calculated values for all genes)
click_tab("Interactive")
wait_for("!!document.querySelector('#plot1 svg, #plot1 canvas')", "the interactive plot")
check(TRUE, "Interactive tab: the plot of all genes is drawn")
invisible(ev("Shiny.setInputValue('genetext', 'smu-1'); $('#actionsearch').click(); true")); Sys.sleep(3)
gid <- ev("document.querySelector('#geneid') ? document.querySelector('#geneid').innerText : ''")
cat("gene search 'smu-1' ->", substr(gsub("\n", " / ", gid), 1, 150), "\n")
check(nchar(gid) > 0, "Interactive tab: the gene search answers")
shot("3_interactive.png")

# 4. Software, Background and About tabs
click_tab("Software")
links <- ev("Array.from(document.querySelectorAll('.tab-pane.active a')).map(a => a.href).filter(h => h.includes('zenodo.org/records/24769891/files/')).length")
check(links == 7, paste0("Software tab: 7 links to the Zenodo record (", links, ")"))
check(!grepl("amazonaws|exrcsdrive", ev("document.body.innerHTML")), "no link to the old Amazon bucket or the KAUST file drive")
shot("4_software.png")
click_tab("Background")
bg <- ev("document.querySelector('.tab-pane[data-value=\"Background\"]').innerText")
check(nchar(bg) > 1000 && !grepl("genome browser", bg, ignore.case = TRUE), paste0("Background tab (", nchar(bg), " characters): no mention of a genome browser"))
click_tab("About")
txt <- ev("document.querySelector('.tab-pane[data-value=\"About\"]').innerText")
check(grepl("2017 to 2027", txt) && grepl("christianfj@gmail.com", txt), "About tab: positions 2017 to 2027 and the Gmail address")
check(!grepl("alogirhtm|igv.js|cfjensen@kaust", txt), "About tab: the typo, the browser sentence and the old KAUST address are gone")
shot("5_about.png")

check(length(errors) == 0, paste0("no JavaScript errors (", length(errors), ")"))
invisible(b$close())
cat(if (ok) "\nBROWSER CHECK PASSED\n" else "\nBROWSER CHECK FAILED\n"); quit(status = if (ok) 0 else 1)
