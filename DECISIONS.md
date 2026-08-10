# Decisions

Every non-obvious choice, in the format:

```
## [Date] Short title
**Chose:** what was done
**Over:** the alternative rejected
**Because:** the actual reason, including what it costs
**Would revisit if:** the condition that would change the answer
```

Newest at the bottom.

---

## [2026-08] Ubuntu 24.04 LTS over 26.04
**Chose:** Ubuntu 24.04 LTS in WSL2.
**Over:** Ubuntu 26.04 LTS (released April 2026).
**Because:** the scientific toolchain is tested against the established LTS long before the newest; on 24.04 errors are already-solved problems. Canonical gates the 24.04->26.04 upgrade on the 26.04.1 point release (July 2026), the standard "still settling" signal. 26.04 also swaps core utils to a Rust reimplementation (uutils), nonzero risk for zero benefit here.
**Would revisit if:** a required package needed 26.04 specifically (none do).

## [2026-08] WSL memory cap 48 GB, processors 12
**Chose:** `.wslconfig` with `memory=48GB`, `processors=12`.
**Over:** leaving the WSL2 default (50% RAM = 29 GiB) or capping at 32 GB.
**Because:** the cap is a ceiling, not a reservation, so 48 costs nothing when idle; it was sized to fit a human STAR index (~32 GB) with headroom for OS/cache. `processors=12` leaves 12 logical CPUs for Windows and reflects that half the cores are slower Zen5c. NOTE: this setting is the outer bound the VM sees, not a per-task throttle and not fast-core pinning.
**Would revisit if:** STAR/single-cell workloads need more (raise cap); or Windows becomes starved during runs (lower it). For the matrix-only Project 1 this is now pure headroom.

## [2026-08] Docker Desktop + WSL2 integration over native engine
**Chose:** existing Docker Desktop, WSL2 integration enabled for Ubuntu-24.04.
**Over:** installing a second native Docker Engine inside Ubuntu.
**Because:** the WSL2 backend exists to expose one engine into WSL distros; a second install creates "which daemon" confusion.
**Would revisit if:** moving to a headless/server context with no Docker Desktop, where the native engine (or rootless Docker) is correct.

## [2026-08] Base image bioconductor/bioconductor_docker:RELEASE_3_23
**Chose:** the Bioconductor image, tag `RELEASE_3_23` (R 4.6.1, Bioconductor 3.23).
**Over:** `rocker/r-ver` (bare R) or `rocker/rstudio`.
**Because:** it ships the system libraries Bioconductor packages compile against; bare r-ver means owning that dependency list by hand. rocker/rstudio bundles an IDE/web-server into what should be a runtime image, conflating dev and execution environments. Pinning the image *tag* is the real reproducibility guarantee; the exact R patch (4.6.1) is inherited from the image, not chosen.
**Would revisit if:** a future project needs a different Bioconductor release (pull that tag; do NOT upgrade this image under existing projects).

## [2026-08] Reproducibility via container + renv
**Chose:** Docker for the environment + `renv` for R package pinning.
**Over:** container + a date-pinned CRAN/Bioc snapshot (Posit Package Manager).
**Because:** container pins the built result; renv pins the build recipe so rebuilds are deterministic. `renv.lock` is a reviewable text artifact in git and is widely recognised. The two mechanisms are alternatives; using both without reason would be cargo-cult.
**Would revisit if:** the team standard were snapshot-based repos, or renv restore times became a real bottleneck.

## [2026-08] Dataset: GSE313307 (AD cortex, systemic infection)
**Chose:** GSE313307 (Pegoraro/Lunnon, bioRxiv 2025.10.23.682825).
**Over:** GSE302306 (sorted neutrophils), GSE335824 (sepsis fluid-treatment, no healthy arm), GSE264050 (sorted PD neuronal nuclei).
**Because:** it is the only candidate clearing all five requirements: bulk human cortex (confirmed from methods), n=202, rich covariates (age/sex/TIN/PMI/brain bank/infection), composition-heterogeneous tissue, and a published DE result (763 DEGs). The rejected three each failed the composition requirement (sorted) or the contrast requirement (treatment-vs-treatment).
**Would revisit if:** reproduction reveals the posted count matrix can't recover the paper's filtered gene set or DEG counts (would fall back to reprocessing from SRA — a Project-2-flavoured task).

## [2026-08] Scope: count-matrix-only (defer STAR to Project 2)
**Chose:** start from the published count matrix; no alignment in this project.
**Over:** a hybrid running STAR on a few samples for practice alongside the analysis.
**Because:** a STAR run that feeds nothing dilutes the project's story; one deep thing beats two partial things. Deferring STAR to P2 gives the portfolio a deliberate skills arc (P1 = interrogate a matrix; P2 = build the upstream half properly).
**Would revisit if:** a target role specifically wanted alignment evidence in this repo and P2 didn't exist yet.

## [2026-08] Script numbering: sequential, gapped by tens
**Chose:** `10_`, `20_`, `30_` ... numbered scripts; order is the pipeline.
**Over:** flat named modules + a master orchestration script.
**Because:** the analysis is linear; numbering makes it self-documenting for a reviewer. Gapping by tens absorbs mid-project inserts without renumbering.
**Would revisit if:** the workflow becomes branching/non-linear (a master-script DAG would read better).

## [2026-08] Outputs organised by type, not by script
**Chose:** `outputs/figures|tables|report/`.
**Over:** `outputs/<script-number>/`.
**Because:** coupling outputs to script numbers orphans them on renumber/split (the failure mode that made a prior thesis layout drift). Provenance lives in descriptive filenames, not folders.
**Would revisit if:** figure count grows enough to warrant theme subfolders (`figures/qc|de|enrichment/`), still by-what-it-is.
