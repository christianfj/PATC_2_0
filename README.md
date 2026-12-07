# PATC: periodic A/T clusters in DNA sequences (a Shiny app for *C. elegans* transgene design)

A Shiny app that finds **periodic A/T clusters (PATCs)** in a DNA sequence. PATCs are A/T-rich stretches with a ~10 bp spacing that are common in the
non-coding regions of germline genes in *C. elegans* and that help transgenes to escape silencing in the germline. You paste (or upload) a sequence;
the app reports how much of it is in phase, shows the A/T spacing and its periodicity, and colors the sequence. A second page shows precomputed
PATC values for the genes of the *C. elegans* genome.

* **Papers:** Frøkjær-Jensen, C. et al. (2016). *An abundant class of non-coding DNA can prevent stochastic gene silencing in the C. elegans germline.*
  Cell 166:343-357 ([doi:10.1016/j.cell.2016.05.072](https://doi.org/10.1016/j.cell.2016.05.072)). The original PATC algorithm: Fire, A., Alcazar, R. and
  Tan, F. (2006) Genetics 173:1259-1273 ([doi:10.1534/genetics.106.057364](https://doi.org/10.1534/genetics.106.057364)). PATCs in extrachromosomal arrays:
  Aljohani, M.D. et al. (2020) Nat Commun 11, 6300 ([doi:10.1038/s41467-020-19898-0](https://doi.org/10.1038/s41467-020-19898-0)).
* **Online version:** [www.wormbuilder.org/patc](https://www.wormbuilder.org/patc/) (hosted by the laboratory; it may be retired without notice,
  so this repository is the permanent way to use the tool).
* **Downloads of the app** (precomputed tables), with a permanent DOI: [10.5281/zenodo.24769891](https://doi.org/10.5281/zenodo.24769891)
* **This software, with the Docker images:** [10.5281/zenodo.24920358](https://doi.org/10.5281/zenodo.24920358) (all versions)

## Who made it
Developed by **Amhed M. Vargas-Velazquez** in the Frøkjær-Jensen laboratory (KAUST). The app wraps a Pascal program written in 2015. This copy keeps
his history and is archived for the scientific record by Christian Frøkjær-Jensen. Changes are listed under "What changed in this copy".

## Run it with Docker (no R, no Pascal compiler needed)
```sh
docker run -d --name patc -p 3838:3838 ghcr.io/christianfj/patc_2_0:latest      # then open http://localhost:3838
docker exec patc patc-check                                                      # optional: repeats 24 reference cases
```
Step by step: [docs/QUICKSTART.md](docs/QUICKSTART.md). The image compiles the Pascal program from `source/` with Free Pascal 3.2.2, so it runs on
Intel/AMD and Apple Silicon/ARM alike. The build fails unless 24 cases (both demo sequences, three thresholds, both algorithms, both display modes) reproduce
the results of the originally shipped x86-64 program. (On ARM the program prints one constant, 1.0, with fewer digits in two unused columns of one output file;
the tests normalize that.) The base image is pinned by digest, the CRAN packages by a dated snapshot, and it runs without root.

## Run it yourself
You need R (4.x), `awk`, `perl`, `fold`, `tr` and a Pascal compiler (`fpc`). `Biostrings` is a Bioconductor package.

```r
install.packages(c("shiny", "shinythemes", "ggvis", "ggplot2", "DT", "shinyWidgets", "Cairo", "BiocManager"))
BiocManager::install("Biostrings")
```
```sh
git clone https://github.com/christianfj/PATC_2_0
cd PATC_2_0/source && fpc NewPATC052115Balanced.pas && mv NewPATC052115Balanced ../PATC/ && cd ..
R -e "shiny::runApp('.', host = '127.0.0.1', port = 5100)"     # then open http://127.0.0.1:5100
```
The repository also contains a precompiled x86-64 Linux binary; on other systems compile as above. `PATC/` must be writable: the app keeps a temporary
folder per visit in `PATC/users/` and removes it at the end of the visit.

## How it works
User -> `ui.R` -> `server.R` -> `PATC/patc.sh` -> `NewPATC052115Balanced` (compiled Pascal) -> `server.R` -> `ui.R` -> User

* `ui.R`, `server.R`: the interface and the calls to the program.
* `PATC/patc.sh`: shell script that runs the Pascal program in the visit's temporary folder.
* `PATC/PATCsGenesChristianData.tsv`: gene information and PATC values (data of Frøkjær-Jensen et al., 2016) for the Interactive page.
* `source/NewPATC052115Balanced.pas`: the program, with the "balanced" PATC algorithm (it subtracts off-helical A/T spacings to reduce false positives
  in repeats and A/T-rich genomes).
* `www/`: the busy animation.

## Tests
`tests/pipeline/pipeline_check.sh <app folder>` runs 24 cases through `patc.sh` and compares every output file with `tests/pipeline/expected`.
`tests/unit/helpers_check.R` checks the input validation and the periodicity calculation (30 checks; see "Security fixes").
`tests/browser/browser_check.R` drives the app in headless Chrome (19 checks: the pages, a pasted and an uploaded sequence, the refusal of over-long
sequences and non-numeric thresholds, the interactive plot, the links).
The Docker build runs the first; `docker exec patc patc-check` repeats it.

## What changed in this copy
Google Analytics and the dead genome-browser code (igv) were removed; downloads point to the Zenodo archive instead of an Amazon bucket that is being closed;
the About tab was rewritten (past tense, credits, spelling); `CITATION.cff`, `.zenodo.json`, the Dockerfile, the tests and this README were added.
The algorithm and its output are unchanged, except for the security fixes below, which do not change any result.

## Security fixes (version 1.1.0)
A code review of the published app found two problems, both fixed here:
1. **Shell command injection.** The phasing threshold was put into a shell command as sent by the browser. The slider offers only whole numbers, but a
   crafted request could send text that the shell would run. The server now accepts only a whole number from 1 to 99 (`R/helpers.R`), and `PATC/patc.sh`
   also refuses any argument that is not a plain value.
2. **A long pasted sequence could crash the server.** The "50 Kb" limit existed only on the web page. The A/T spacing plot computed all pairwise
   distances between A/T positions, which needs about 10 GB of memory for 50 kb of pure A/T. The server now enforces the 50 Kb limit, and the distance
   counts are computed with a Fourier transform that gives exactly the same numbers (tested on 47 random sequences and both demo sequences, including the
   periodicity reported) using almost no memory.

## Known issues (not fixed)
The review also found the following; none affects the results.
* The phasing-threshold slider has the same internal name (`thres`) on the "Sequence Input" and "Fasta Input" tabs. Shiny uses only the first, so the
  slider on the FASTA tab probably has no effect (the one on the sequence tab is used for both).
* The table of 20,000 genes is read again at every visit (slow start); `ggvis` (Interactive tab) is no longer actively developed; about 80 lines of
  commented-out code remain; clicking the FASTA button without choosing a file writes an error to the log.
* FASTA uploads are accepted up to 300 MB, while the Pascal program is set up for sequences up to 1,000,000 bases.
* piRNAi (a separate repository) has no comparable problems, but its five cluster designs are near-copies of one block of code, and the GenBank file
  is written when the download button is drawn, so after a failed second design the download can still offer the previous gene's file.

## Licence
MIT, see [LICENSE](LICENSE).

## Contact
Questions about the method or the tool: Christian Frøkjær-Jensen, <christianfj@gmail.com>. Questions about the code: Amhed M. Vargas-Velazquez,
<amhed.velazquez@kaust.edu.sa>.

## Acknowledgements
Gallery apps of the Shiny project were the inspiration; the deployment scheme follows Jacques Serizay's [RegAtlas](https://github.com/js2264/RegAtlas).

## Citation
Please cite the papers above. GitHub's "Cite this repository" (from `CITATION.cff`) gives the Cell 2016 reference.

To cite the software itself (the version that you used, with the Docker image archived next to it):
* version 1.1.0 (released 2026-12-07): [10.5281/zenodo.24920359](https://doi.org/10.5281/zenodo.24920359)
* all versions (this DOI always points to the latest): [10.5281/zenodo.24920358](https://doi.org/10.5281/zenodo.24920358)
