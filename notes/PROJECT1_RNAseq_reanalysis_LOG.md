# Project 1: Containerized RNA-seq Reanalysis with Confounder Handling

**Running project log.** Regenerated at each stage gate. Reads top to bottom as the full story of what was built and why.

**One-line aim:** reproduce a published bulk-brain Alzheimer's differential-expression result from its count matrix, then interrogate the authors' handling of technical confounding and cell-type composition, in a fully containerized, version-pinned, reproducible analysis.

**Scope note (updated):** This project is **count-matrix-only**. No alignment, no FASTQ, no STAR, no Nextflow. The upstream raw-reads-to-counts half (STAR, alignment at human scale) is deliberately deferred to Project 2, so each project is deep rather than both shallow. See "Scope decision" below.

---

## Stage 0: Environment

**Goal of this stage:** a reproducible Linux environment on a Windows laptop, with the container engine reachable, before any analysis code exists. Failure would look like: an environment that works today but silently drifts, or that can't run the containerized analysis at all.

### Platform: WSL2 + Ubuntu 24.04

**Chose:** WSL2 with Ubuntu 24.04 LTS, running on Windows.
**Over:** (a) native Windows R with no reproducibility layer; (b) a cloud VM.
**Because:** the container/reproducibility toolchain (Docker, the Bioconductor image) is Linux-native, and learning it locally is where mistakes are free. Cloud would add a second new thing to learn at once. Native Windows R would drop the containerization story, which is half the engineering value.
**Would revisit if:** the analysis outgrew the laptop, at which point the same container moves to a cloud host with minimal change. (With the matrix-only scope, this is very unlikely.)

**Ubuntu 24.04 over 26.04:** 24.04 chosen despite 26.04 LTS being available (released April 2026). The scientific toolchain (R, Bioconductor system libraries, Docker interactions) is tested against the established LTS long before the newest one; on 24.04 every error is already a solved problem elsewhere. Canonical themselves gate the 24.04->26.04 upgrade path on the 26.04.1 point release (July 2026), the standard signal that `.0` is still settling. 26.04 also switches core utilities to a Rust reimplementation (uutils), a nonzero risk for zero benefit here. Would revisit if a required package needed 26.04 specifically (none do).

### Resource allocation via `.wslconfig`

**Problem observed:** fresh WSL2 reported only 29 GiB RAM and 24 logical processors. The RAM figure is WSL2's default of 50% of physical RAM (verified against Microsoft's `.wslconfig` reference), not the full 64 GB installed.

**File created:** `C:\Users\JoshK\.wslconfig` (must live on the Windows side; it configures the WSL VM, which sits above Linux, so it can't live in the Linux home).

```ini
[wsl2]
memory=48GB
processors=12
```

**memory=48GB:** originally sized so a human STAR index (~30-32 GB) would fit with headroom. STAR was later cut from this project (see scope decision), so for Project 1 this cap is now comfortable headroom rather than a constraint. Kept at 48 GB because future projects (STAR in Project 2, single-cell) will want it. The cap is a *ceiling, not a reservation*: WSL2 borrows up to it as needed and releases memory back to Windows when idle, so a high cap costs nothing when idle.

**processors=12:** the chip is 12 physical cores / 24 threads, half of them slower Zen5c cores. 12 exposes half the logical CPUs to Linux and leaves 12 for Windows. This setting is the *outer bound* on CPUs the VM can see; it does **not** pin work to the fast cores (the Windows scheduler decides that) and is **not** a per-task concurrency throttle. Two layers: `.wslconfig` = outer bound; any parallel/pipeline config = real throttle.

**Verification:** after `wsl --shutdown` (required; the cap only re-reads on a full VM restart) and reopening, `free -h` reported 47 GiB and `nproc` reported 12.

**Why 47 GiB and not 48:** expected, not a fault. (1) the kernel's own footprint is never counted in "total," so `free` always reads slightly under any cap; (2) `48GB` is decimal (48x10^9 bytes) while `free -h`'s `Gi` is binary gibibytes (2^30). Rule carried forward: off by a few percent is usually units/overhead; off by half (like the initial 29) is a real misconfiguration.

### Filesystem discipline

**Rule:** project work lives under `/home/joshk` (native ext4 on the WSL virtual disk), never under `/mnt/c` (the Windows drive mounted across a translation layer). Cross-filesystem I/O on `/mnt/c` is dramatically slower for many-small-file access. The only legitimate `/mnt/c` touch: creating `.wslconfig`, which must live on the Windows side.

### Container engine: Docker Desktop + WSL2 integration

**Chose:** existing Docker Desktop with its WSL2 backend, integrated into Ubuntu-24.04.
**Over:** a second, native Docker Engine inside Ubuntu.
**Because:** Docker Desktop's WSL2 backend exists precisely to expose one engine into WSL distros; a native engine alongside it would create two competing installations.

**Setup path actually taken (recorded because each error taught something):**
1. `docker run hello-world` from Command Prompt vs bash clarified that CMD (`C:\>`) and bash (`user@host:~$`) are different shells; the analysis calls Docker from *bash*, so that's where it must be tested.
2. First bash attempt: "could not be found in this WSL 2 distro" -> WSL integration was off for Ubuntu-24.04 (per-distro toggle). Enabled in Docker Desktop -> Settings -> Resources -> WSL Integration.
3. Next: "permission denied ... docker.sock" -> user not in the `docker` group. Fixed with `sudo usermod -aG docker $USER`. The `-a` (append) is essential; bare `-G` would replace all supplementary groups and could drop the user from `sudo`. A fresh login shell picked up the group without needing `wsl --shutdown`.
4. Verified with `groups` (docker present) and a clean `hello-world`.

**Security note logged:** membership in the `docker` group is effectively passwordless root on the host (the daemon runs as root). Fine on a personal single-user laptop; on a shared cluster the right answer would be rootless Docker or an admin-managed setup.

### Base image: `bioconductor/bioconductor_docker:RELEASE_3_23`

**Chose:** the Bioconductor image, pinned to `RELEASE_3_23`.
**Over:** `rocker/r-ver` (bare R) or `rocker/rstudio`.
**Because:** the Bioconductor image ships the *system libraries* (libxml2, libcurl, GSL, netcdf, etc.) that Bioconductor packages compile against. On bare `r-ver` you own that dependency list yourself. `rocker/rstudio` was rejected for the execution image because bundling an IDE (a web server) into a runtime image conflates development with execution environment; running RStudio Server *from* this image for interactive work is fine (that's a dev environment, a separate concern).
**Verified:** the image contains R 4.6.1, correct for Bioconductor 3.23 (3.23 requires the R 4.6 series; the exact patch is whatever the image ships, and pinning the image *tag* is the real reproducibility guarantee, not chasing a specific R patch).
**Reuse across projects:** one image, many containers. Other projects can reuse this base; each should pin its own tag and build a thin project layer rather than mutating a shared image.

### Reproducibility mechanism: container + `renv`

**Chose:** container for the environment + `renv` for R package pinning.
**Over:** container + a date-pinned package repository (Posit Package Manager snapshot).
**Because:** the container pins the *built result*; renv/the snapshot pin the *build recipe* so a rebuild is deterministic. renv chosen because `renv.lock` is a visible, reviewable text artifact in git and is widely recognized. These two are alternatives to each other, not both needed; carrying both without reason would be the cargo-cult failure.

### CRAN vs Bioconductor (recorded as a lesson)

`install.packages()` reaches only CRAN; Bioconductor packages (recount3, DESeq2, limma, sva) install via `BiocManager::install()`, which also resolves CRAN dependencies. Inside a pinned container, answer **`n` (none)** to the "update packages?" prompt by default; mass-updating drifts away from the pinned versions the container exists to freeze.

---

## Stage 1: Dataset selection

**Goal of this stage:** find a dataset that can actually support the scientific question, and be able to defend *why* it was chosen and others rejected. Failure looks like committing to a dataset, scaffolding around it, then discovering mid-project it can't support the composition analysis.

### The five requirements (the selection rubric)

1. Human bulk RNA-seq (not sorted/isolated single cell type; the composition mixture is the substrate of the whole project).
2. n >= ~40 (SVA/deconvolution unstable below ~30).
3. Real covariates in the metadata (age, sex, batch/site, RIN/PMI; the thing you adjust *for*).
4. Composition-heterogeneous tissue (so composition shift can masquerade as DE; the phenomenon being audited).
5. A published DE result to audit against.

**Cheapest-first reject scan** (built from real rejections during the search):
1. Sorted / isolated / purified / CD-marker / single-nucleus -> reject (no mixture). *Check this FIRST; it's fatal and hides in the tissue-prep sentence, not the title.*
2. Contrast isn't disease-vs-control (treatment-vs-treatment, timepoint-vs-timepoint) -> probably reject (weak/absent composition shift).
3. Cell line / in vitro -> reject.
4. n per group in single digits -> reject.
5. Not human / not RNA-seq / not Series -> reject.

### recount3 catalog exploration (method, kept for reuse)

- `available_projects("human")` -> 8,882 human studies x 6 columns.
- The 6 columns support only two filters: `file_source == "sra"` (studies with papers + SRA->GEO bridge; GTEx/TCGA are the other file_sources, tissue-split, healthy-only or tumor/controlled-access) and `n_samples`. Covariates/tissue/DE-result are NOT in the catalog; they require per-study lookup.
- Filtered `sra` + `n_samples >= 40` -> 1,287. Raised floor to 80 -> ~600. Still too many to hand-check, so pivoted to GEO/literature-driven selection (find a paper with the right design, bridge its GSE->SRP, confirm against the recount3 list).
- **`subset()` vs bracket indexing:** identical results; `subset()` is convenient interactively (bare column names) but discouraged in scripts due to non-standard evaluation. Use explicit `df$col` indexing or dplyr in committed code.
- **GSE != SRP:** a GEO Series accession maps to an SRA study accession but the numbers differ; bridge via the study's Relations -> SRA link, not string-matching the GSE against recount3's `project`.

### Rejected candidates (the reasoning is the interview material)

- **GSE302306** (CD66b+ neutrophils, cardiac surgery/sepsis): rejected; sorted single cell type. Also raw files lost.
- **GSE335824** (whole blood, sepsis, albumin vs crystalloid): rejected; contrast is treatment-vs-treatment within septic patients, no healthy control arm, minimal disease-driven composition shift; also no published DE result.
- **GSE264050** (Parkinson's, prefrontal cortex): rejected; "sorted to isolate neuronal nuclei," single cell type despite excellent covariates, disease-vs-control design, and a published DE result. The fatal flaw hid in one clause of the design field.

### Dataset committed: GSE313307

**"Systemic infections alter cortical transcriptional signatures in Alzheimer's disease"** (Pegoraro et al., Lunnon lab, University of Exeter). bioRxiv 2025.10.23.682825 (preprint; not yet peer-reviewed). SRA: PRJNA1378909.

Clears all five requirements:
1. **Bulk** human prefrontal cortex; confirmed from methods: "cut to collect 30mg ... milled over liquid nitrogen ... Qiagen AllPrep" (homogenized whole tissue, no sorting). Authors name bulk tissue as a study caveat themselves.
2. **n = 202** (113 AD / 89 control); the no-infection slice alone is 52 control / 55 AD.
3. **Rich covariates** (Table 1): age, sex, TIN (transcript integrity number), PMI (post-mortem interval), brain bank, infection status.
4. **Composition-heterogeneous**: bulk cortex; six cell types the authors estimate (neurons, microglia, OPC, oligodendrocytes, astrocytes, endothelial).
5. **Published DE result**: 763 DEGs (AD vs control, no infection); 122 (AD vs control, with infection); gene lists in supplementary tables.

**Data in hand:** raw count matrix `GSE313307_raw_count.csv.gz` (13 MB) on GEO; the project's starting line. Raw reads in SRA if ever needed (not needed here).

**What the authors already did (this reframes the project):** Salmon 1.8 quantification -> `filterByExpr` (edgeR, min count 10, 80% of samples) -> 16,593 genes -> PCA vs covariates (PC1 correlated with library size, TIN, sequencing plate) -> ComBat (sva) for batch -> CIBERSORT for cell proportions -> limma DE with AD status, infection, interaction, adjusting for brain bank, age, sex, and estimated cell proportions. Their analysis code is public (github.com/UoE-Dementia-Genomics/ADInfection_transcriptomics_analysis).

**Project framing given that:** primary goal is a faithful **reproduction** ("recreate the figures/results") from the count matrix; a legitimate, defensible skill demonstration and the main learning target. Because their pipeline and code are public, the repo must state clearly what it *adds*. Audit probes to raise as they arise:
- confounder-vs-mediator: they adjust DE for cell proportions, but neuronal loss/gliosis *is* AD biology; does adjusting it away remove real signal? What happens to the 763 DEGs without composition adjustment?
- robustness of the composition adjustment to a different deconvolution method/reference.
- whether ComBat (batch = sequencing plate) risked removing real signal if plate correlated with AD status.

---

## Scope decision: matrix-only (STAR/Nextflow cut from this project)

**Chose:** start from the published count matrix; no alignment, FASTQ, STAR, or Nextflow in Project 1.
**Over:** a hybrid where STAR runs on a few samples for practice alongside the matrix analysis.
**Because:** a STAR run that feeds nothing and isn't a deliverable is clutter that dilutes the story; one thing done thoroughly beats two done partially. Deferring STAR to Project 2 gives the portfolio a deliberate arc: P1 = "interrogate a DE result from a matrix, rigorously"; P2 = "build the raw-reads-to-counts half," where STAR is the point rather than squeezed in.
**Would revisit if:** a reviewer specifically needed alignment in this repo; plan is to point them to P2 instead.
**Consequence:** the disk/RAM constraints that drove the Stage 0 sizing are no longer binding for this project (13 MB matrix, not 500 GB of reads). The 48 GB cap is now headroom kept for future projects.

---

## Repo structure (the reusable rule)

**Governing principle:** organize by **pipeline stage** and **data lifecycle**, not by artifact type. (Lesson from thesis, where a by-output-type layout, a folder per plot type with its script inside, scattered single logical stages and tempted upstream-code duplication.)

```
project1_ad_rnaseq/
  README.md            # what a reviewer sees first: question, data, method, findings, what the data cannot show
  DECISIONS.md         # running decision log (Chose / Over / Because / Would revisit if)
  Dockerfile           # environment recipe: FROM bioconductor/... :RELEASE_3_23 + project packages
  renv.lock            # pinned R packages (the reviewable build recipe)
  .gitignore           # keeps large data + generated outputs out of git
  data/
    raw/               # count matrix + raw metadata. NEVER modified. Touched once, then frozen.
    processed/         # filtered counts, CLEANED covariates, deconvolution estimates
  scripts/             # numbered by TENS: 10_, 20_, 30_ ... (gapped so inserts don't force renumbering)
  outputs/
    figures/           # organized by what they ARE, not which script made them; descriptive filenames carry provenance
    tables/
    report/            # rendered Quarto/RMarkdown
  notes/               # this running project log
```

**Script ordering: numbered sequential, gapped by tens.**
**Chose:** `10_`, `20_`, `30_`. **Over:** flat named modules + a master script. **Because:** the analysis is genuinely linear and the numbering makes the pipeline self-documenting for a reviewer reading top-to-bottom; the nine-stage plan already supplies the sequence. Gapped-by-tens absorbs the inevitable mid-project insert without renumbering (and git makes renumbering cheap anyway). **Would revisit if:** the workflow became non-linear/branching, where a master-script DAG would read better.

**Outputs organized by type, not by script number.**
**Chose:** `figures/ tables/ report/`. **Over:** `outputs/<script-number>/`. **Because:** coupling output folders to script numbers re-creates the thesis coupling problem; renumbering or splitting a script would orphan its outputs. Provenance lives in the *filename* (`volcano_AD_vs_control.png`), not the folder. If `figures/` grows unwieldy, subfolder by analysis *theme* (`qc/`, `de/`, `enrichment/`), still by-what-it-is. Not pre-built for this project's ~dozen-figure scale.

**Covariates follow the same raw->processed lifecycle as the counts.**
Raw metadata (messy GEO fields: free-text, inconsistent types, PMI as "45 hours", missing-value codings) lands in `data/raw/` untouched. An early numbered script parses it into a tidy, correctly-typed table (numeric PMI/TIN, factor sex/brain-bank) in `data/processed/`. The **analysis consumes the processed version.** Because covariates are load-bearing here (every model, PCA correlation, and composition adjustment uses them), the cleaning script gets its own numbered stage and its own checkpoint questions; a silent type error (PMI as factor) would corrupt every downstream model.

**Open question for scaffold time:** `.gitignore` policy; code + small config in git, large data + generated outputs likely excluded (reproducible by rerunning). The repo should let someone *regenerate* results from raw data + code, not necessarily *contain* every intermediate. The 13 MB raw matrix is borderline-committable; decide at scaffold.

---

## Interview-test checks

**Stage 0 (environment):**
- Why WSL2 and not native Windows or cloud?
- Why cap memory at 48, and is that cap a reservation or a ceiling?
- What does `processors=12` actually control, and what does it *not* control?
- Why does `free -h` say 47 when the cap is 48?
- Why `/home/joshk` and not `/mnt/c`?
- Why the Bioconductor image over bare `r-ver` or `rocker/rstudio`?
- What does `renv` add that the container alone does not?
- Why did `usermod -aG` need the `-a`, and what would bare `-G` have broken?

**Stage 1 (dataset):**
- What are the five requirements, and which one is fatal-and-easy-to-miss?
- Why is a sorted / single-nucleus dataset disqualifying for *this* project specifically?
- Why were GSE302306, GSE335824, and GSE264050 each rejected?
- Why is GSE313307's already-public pipeline a reason to *choose* it, not avoid it, and what does the repo then have to add?
- Why matrix-only, and why defer STAR to Project 2?
- Why do covariates get their own cleaning stage rather than being used as-downloaded?
