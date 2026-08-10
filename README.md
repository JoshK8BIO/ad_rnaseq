# Project 1: Reanalysis of AD Cortex RNA-seq with Confounder & Composition Handling

> Status: **in progress** (Stage 1 complete: environment + dataset committed). This README is written to be filled in as stages close.

## The question

A published bulk-brain Alzheimer's disease study (Pegoraro et al., bioRxiv 2025.10.23.682825; GEO **GSE313307**) reported **763 differentially expressed genes** between AD and control prefrontal cortex (in donors without a systemic infection), adjusting their differential expression for estimated cell-type composition.

This project **reproduces that result from the published count matrix**, then **interrogates the choices behind it**: how much of the reported signal depends on the composition adjustment, and whether adjusting for cell-type proportions (in a disease where neuronal loss and gliosis are *part of the pathology*) removes real biology along with technical confounding.

## Data

- **Source:** GEO GSE313307 — raw gene count matrix (`GSE313307_raw_count.csv.gz`, ~13 MB). Bulk prefrontal cortex, 202 post-mortem donors (113 AD / 89 control), stratified by respiratory infection at death.
- **Tissue prep (confirmed bulk):** cortex milled over liquid nitrogen, RNA via Qiagen AllPrep — homogenised whole tissue, no cell sorting.
- **Covariates:** age, sex, TIN (transcript integrity number), PMI (post-mortem interval), brain bank, infection status.
- **Raw reads** exist in SRA (PRJNA1378909) but are **not used** — this project is count-matrix-only (see Scope).

## Scope

**Count-matrix-only.** No alignment, FASTQ, STAR, or Nextflow. The raw-reads-to-counts half is deferred to Project 2 so each project is deep rather than both shallow. This repo starts at the count matrix and ends at an audited, reproduced DE result.

## Method (fill in per stage as completed)

- [ ] Covariate cleaning (raw GEO metadata → tidy, typed table)
- [ ] Expression filtering (`filterByExpr`)
- [ ] Normalisation + PCA against covariates (structure diagnostics)
- [ ] Cell-type deconvolution (composition estimates)
- [ ] Surrogate variable / batch handling
- [ ] Differential expression: nested models (unadjusted → covariate-adjusted → composition-adjusted)
- [ ] Comparison of DE gene sets across models (the actual analysis)
- [ ] Enrichment
- [ ] Rendered report

## What this analysis CAN and CANNOT show

*(To be completed honestly as results come in. Placeholder statements of intent:)*

**Can:** whether the reported DE result is robust to (or dependent on) composition adjustment; whether cell-type composition differs between AD and control here; whether the two are related.

**Cannot:** causality; a clean separation of cell-intrinsic transcriptional change from composition shift (adjusting for *estimated* covariates biases standard errors downward, so composition-adjusted p-values are optimistic); ground truth on cell proportions (deconvolution estimates RNA proportion, not cell proportion).

**Key interpretive tension (state, don't resolve prematurely):** in AD, cell-composition shift (neuronal loss, gliosis) may *be* the disease biology rather than a nuisance confounder. The same model fits a confounder and a mediator; which one composition is here is a biological judgment, not a statistical one. This repo states the interpretation it adopts and why.

## Reproducibility

- Environment pinned via Docker (`bioconductor/bioconductor_docker:RELEASE_3_23`, R 4.6.1, Bioconductor 3.23) + `renv.lock`.
- Every non-obvious choice is recorded in `DECISIONS.md`.
- Results are regenerable from `data/raw/` + `scripts/`; large/generated files are gitignored.

## Relationship to the original authors' work

The authors' analysis code is public (github.com/UoE-Dementia-Genomics/ADInfection_transcriptomics_analysis). This repo does **not** claim novel biology. Its contribution is (1) an independent reproduction from the count matrix and (2) a documented sensitivity audit of the composition-adjustment and batch-correction choices. Where results match the paper, that is stated; where they diverge, the divergence is investigated rather than hidden.

## Layout

```
data/raw/         count matrix + raw metadata (never modified)
data/processed/   cleaned covariates, filtered counts, deconvolution estimates
scripts/          numbered by tens (10_, 20_, ...); the order is the pipeline
outputs/          figures/ tables/ report/ (organised by type, not by script)
notes/            running project log
```
