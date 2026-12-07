# Helper functions of the PATC app (loaded automatically by Shiny from the R/ folder).

# The largest pasted sequence the app accepts (the page says "limited to 50 Kb").
MAX_PASTED_BASES <- 50000

# The phasing threshold goes into a shell command, so it must be a plain whole number. Returns the number, or NULL
# when the value is anything else (the slider only offers 5 to 95 in steps of 5, but a browser can send any text).
valid_threshold <- function(x) {
  if (length(x) != 1 || is.null(x) || is.na(x)) return(NULL)
  if (!grepl("^[0-9]{1,2}$", as.character(x))) return(NULL)
  v <- as.integer(as.character(x))
  if (is.na(v) || v < 1 || v > 99) return(NULL)
  v
}

# Number of sequence characters in pasted text (header lines starting with ">" and white space do not count).
count_pasted_bases <- function(text) {
  lines <- unlist(strsplit(paste(text, collapse = "\n"), "\n", fixed = TRUE))
  lines <- lines[!grepl("^>", lines)]
  sum(nchar(gsub("[[:space:]]", "", lines)))
}

# How many pairs of positions lie 1, 2, 3, ... bases apart. Gives exactly what table(dist(starts)) gives (a named
# vector of counts, only for distances that occur) but needs memory in proportion to the sequence length instead
# of to the square of the number of positions (dist() needs about 10 GB for 50 kb of pure A/T). Done with a fast
# Fourier transform: the counts are the autocorrelation of a 0/1 vector that marks the positions.
pair_distance_table <- function(starts) {
  starts <- as.integer(starts)
  if (length(starts) < 2) return(integer(0))
  starts <- starts - min(starts)
  n <- max(starts) + 1L
  m <- 2^ceiling(log2(2 * n))
  x <- numeric(m); x[starts + 1L] <- 1
  ac <- Re(fft(Mod(fft(x))^2, inverse = TRUE)) / m
  counts <- round(ac[2:n])                      # lags 1 .. n-1
  keep <- counts > 0
  stats::setNames(as.integer(counts[keep]), which(keep))
}
