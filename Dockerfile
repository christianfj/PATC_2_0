# PATC app (Periodic A/T Clusters), as a container that runs the same on Intel/AMD and Apple Silicon computers.
#   docker run --rm -p 3838:3838 ghcr.io/christianfj/patc_2_0:<version>      then open http://localhost:3838
# Everything is pinned: the base image by digest, the Free Pascal compiler by version, the CRAN packages by a dated snapshot and
# Bioconductor by release. The PATC program is compiled from its Pascal source inside the image, for the computer the image is
# built for; the build stops unless it reproduces the results of the program that was shipped with the app.
ARG R_IMAGE=rocker/r-ver:4.5.3@sha256:c3f39b365d1077fe24f8e9ab2742e352b6d3950897f51af1624a5bb5550c21c0

# ---- Stage 1: compile the PATC program ----
FROM ${R_IMAGE} AS pascal
RUN apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 update \
 && apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 install -y --no-install-recommends fp-compiler \
 && rm -rf /var/lib/apt/lists/*
COPY source/NewPATC052115Balanced.pas /build/
RUN cd /build && test "$(fpc -iV)" = "3.2.2" \
 && fpc -O2 -oNewPATC052115Balanced NewPATC052115Balanced.pas > compile.log 2>&1 && tail -4 compile.log

# ---- Stage 2: the app ----
FROM ${R_IMAGE}
ARG CRAN_SNAPSHOT=https://p3m.dev/cran/__linux__/noble/2026-09-30
ARG BIOC_VERSION=3.22
ARG VERSION=dev
ARG SOURCE_COMMIT=unknown

LABEL org.opencontainers.image.title="PATC app" \
      org.opencontainers.image.description="Periodic A/T clusters (PATCs) in DNA: web app and the PATC program (Fire et al. 2006; Frokjaer-Jensen et al. 2016, Cell)" \
      org.opencontainers.image.source="https://github.com/christianfj/PATC_2_0" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.revision="${SOURCE_COMMIT}"

# curl: health check; the -dev packages: graphics libraries of the R package Cairo; zlib: Bioconductor package XVector.
RUN apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 update \
 && apt-get -o Acquire::Retries=5 -o Acquire::http::Timeout=30 -o Acquire::https::Timeout=30 install -y --no-install-recommends \
      curl zlib1g-dev libcairo2-dev libxt-dev libtiff-dev libjpeg-dev \
 && rm -rf /var/lib/apt/lists/*

# R packages: from the dated CRAN snapshot, and Biostrings (with what it needs) from Bioconductor release ${BIOC_VERSION}.
# The versions that were installed are written to a file in the image.
RUN R -q -e "options(repos = c(CRAN = '${CRAN_SNAPSHOT}'), Ncpus = max(1, parallel::detectCores())); \
      install.packages(c('shiny', 'shinythemes', 'ggvis', 'ggplot2', 'DT', 'shinyWidgets', 'Cairo', 'BiocManager')); \
      BiocManager::install('Biostrings', version = '${BIOC_VERSION}', update = FALSE, ask = FALSE)" \
 && R -q -e "stopifnot(startsWith(as.character(packageVersion('Biostrings')), '2.78')); \
      p <- c('shiny', 'shinythemes', 'ggvis', 'ggplot2', 'DT', 'shinyWidgets', 'Cairo', 'Biostrings'); \
      cat(sprintf('%s %s\n', p, vapply(p, function(x) as.character(packageVersion(x)), '')), sep = '', \
          file = '/usr/local/share/patc-packages.txt')" \
 && cat /usr/local/share/patc-packages.txt && rm -rf /tmp/*

# Run as an unprivileged user; the app writes a temporary folder per visit into PATC/users.
RUN useradd --create-home --uid 1000 app
WORKDIR /app

COPY LICENSE README.md CITATION.cff ui.R server.R /app/
COPY R /app/R
COPY www /app/www
COPY PATC /app/PATC
COPY tests /app/tests
COPY --from=pascal /build/NewPATC052115Balanced /app/PATC/NewPATC052115Balanced
COPY docker/start.R /usr/local/share/patc/start.R
COPY docker/patc-check /usr/local/bin/patc-check
RUN chmod 755 /usr/local/bin/patc-check && mkdir -p /app/PATC/users && chown app:app /app/PATC/users

# Build-time checks: the packages must load, and the compiled PATC program must give exactly the results of the shipped one.
RUN R -q -e "suppressPackageStartupMessages({library(shiny); library(shinythemes); library(ggvis); library(ggplot2); library(DT); library(shinyWidgets); library(Cairo); library(Biostrings)})" \
 && sh /app/tests/pipeline/pipeline_check.sh /app

ENV PATC_APP_VERSION=${VERSION} PATC_APP_COMMIT=${SOURCE_COMMIT}
USER app
EXPOSE 3838
HEALTHCHECK --interval=30s --timeout=5s --start-period=40s --retries=3 \
  CMD curl -fsS http://localhost:3838/ > /dev/null || exit 1

CMD ["Rscript", "/usr/local/share/patc/start.R"]
