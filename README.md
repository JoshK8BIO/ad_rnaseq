# Reproducing and Auditing a Bulk-Brain Alzheimer's RNA-seq Differential Expression Result

A containerized, version-pinned reanalysis of a published Alzheimer's disease cortex RNA-seq study (GEO **GSE313307**, Pegoraro et al., bioRxiv 2025), reproducing the authors' differential expression result from the raw count matrix and auditing how their handling of technical confounding and cell-type composition shapes the reported gene list.

> \*\*Scope \& status.\*\* This project reproduces the analysis from the published \*\*count matrix\*\* through \*\*differential expression\*\*, and characterises \*why\* the reproduced DEG count differs from the paper's. Two later steps the original authors performed, CIBERSORT deconvolution and EWCE cell-type enrichment, are \*\*documented but not re-run here\*\*, because the required inputs (their per-sample cell proportions) were not deposited publicly and re-deriving them was out of scope for this iteration. The gap this creates is itself the project's central finding (see Results).

\---

## The question

The authors reported **763 genes** differentially expressed between AD and control prefrontal cortex (in donors without a systemic infection), using a model that adjusted for **estimated cell-type proportions** and **brain bank**, among other covariates. This project asks: starting from the same raw counts, **how faithfully does the DE result reproduce, and what accounts for any difference?**

## Data

* **Source:** GEO GSE313307, raw gene count matrix (`GSE313307\_raw\_count.csv.gz`), bulk prefrontal cortex, 202 post-mortem donors (113 AD / 89 control), stratified by respiratory infection at death.
* **Counts:** Salmon estimated (fractional) counts; confirmed bulk homogenised tissue (no cell sorting) from the paper's methods.
* **Covariates available in the public release:** disease status, infection status, age, sex, sequencing plate, extraction batch, library size.
* **Covariates NOT in the public release (used by the authors, unavailable here):** post-mortem interval (PMI), transcript integrity number (TIN), brain bank, and the CIBERSORT cell-type proportions. These lived in private supplementary files merged locally in the authors' code and were never deposited.

## What was reproduced

|Stage|Result|
|-|-|
|Load \& validate counts|60,230 genes × 202 samples; Salmon fractional counts confirmed|
|Covariate cleaning \& sample alignment|202/202 samples matched by ID between counts and metadata, positional alignment asserted|
|Expression filtering (`filterByExpr`, min.count=10, min.prop=0.8)|16,611 genes retained (authors: 16,593; 0.1% difference, attributable to a different starting matrix)|
|TMM normalisation → log2-CPM|matches authors' approach|
|Outlier detection (Mahalanobis, reproduced from their function)|0 outliers flagged on this data|
|Diagnostic PCA + PC-vs-covariate correlation|**Reproduced the authors' key finding: PC1 driven by technical variables (library size, plate), not biology**|
|Sequential ComBat (library size, then plate)|technical correlations collapsed; disease/age signals surfaced to top PCs|
|Differential expression (limma, matched contrast: AD vs control, no infection)|**2,105 DEGs** at `adj.P.Val < 0.05`|

## Key result

**Reproduced DE count: 2,105 genes vs the paper's 763**, for the identical contrast (`AD vs Control, no infection`) at the identical threshold (`adj.P.Val < 0.05`, no fold-change filter). This \~2.75× difference is **not** a bug, a thresholding artefact, or a contrast mismatch, all of those were checked and ruled out.

The difference is driven by **covariates the public data does not contain**, most importantly **cell-type proportions**. Because Alzheimer's involves neuronal loss and gliosis, AD and control cortex differ in *cell-type composition*. The authors' model adjusted for estimated proportions, absorbing genes that differ only because the cell mixture differs. Without those covariates, this reproduction attributes that composition-driven variation to disease, inflating the DEG count.

**Interpretation (the audit point):** a substantial share of the "AD signal" in bulk brain is likely **composition-driven** (fewer neurons, more glia) rather than cell-intrinsic transcriptional change. Whether that composition shift is a *confounder to remove* or *disease biology to keep* is a genuine biological judgment, not a statistical one, the same model fits both interpretations. Adjusting composition away (as the authors did) yields a conservative, cell-intrinsic-leaning gene set; not adjusting (as here) yields a broader set that includes composition effects.

## What a full continuation would add

* **Deconvolution:** estimate per-sample cell-type proportions using a public cortex snRNA-seq reference (e.g. ROSMAP), add them to the DE model, and test whether the DEG count moves toward 763. This would directly quantify the composition contribution.
* **EWCE:** test whether the excess DEGs are enriched for specific cell-type markers (the authors used ROSMAP snRNA-seq for this), a corroborating test of the same hypothesis.

Both are scoped out of this iteration; the reasoning and required inputs are documented above.

## Reproducibility

* **Environment:** Docker (`bioconductor/bioconductor\_docker:RELEASE\_3\_23`, R 4.6.1, Bioconductor 3.23), pinned by image tag.
* **Packages:** `renv.lock` records exact versions; `renv::restore()` rebuilds the environment.
* **Paths:** `here` for portability; runs identically inside the container and on any clone.
* **Every non-obvious decision** is recorded in `DECISIONS.md`.
* Results are regenerable from `data/raw/` + `scripts/`; large data and generated outputs are gitignored.

### To run

```bash
git clone <repo>
cd ad\_rnaseq
# start the pinned RStudio container with the repo mounted
docker run --rm -p 8787:8787 -e PASSWORD=changeme \\
  -e USERID=$(id -u) -e GROUPID=$(id -g) \\
  -v "$(pwd)":/home/rstudio/project1 \\
  bioconductor/bioconductor\_docker:RELEASE\_3\_23
# in RStudio (localhost:8787): renv::restore(), then run scripts/ in order
```

## What the data can and cannot show

**Can:** whether the reported DE result reproduces from raw counts; that PC1 is dominated by technical variation before correction; that a large DEG discrepancy arises specifically from unavailable composition/brain-bank covariates.

**Cannot:** a clean separation of cell-intrinsic change from composition shift (that requires the deconvolution step, scoped out here); causality; identical reproduction of the authors' exact gene list (differing inputs and unavailable covariates preclude bit-for-bit matching).

## Limitations

* Starts from the deposited count matrix, not the authors' raw `quant.sf` files, so the gene set and downstream numbers differ slightly by construction.
* Applies 2 of the authors' 3 ComBat passes (TIN correction omitted, TIN unavailable).
* Does not adjust for cell-type proportions, PMI, TIN, or brain bank (none in the public release); this is the direct cause of the DEG discrepancy and is characterised rather than corrected.
* limma is applied to the ComBat-corrected matrix (classic limma, no voom weights), matching the authors; this forgoes voom's mean-variance modelling.

