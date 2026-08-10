# scripts/

Numbered by **tens** — the number order is the pipeline order. Gaps (10, 20, 30…)
leave room to insert a step (e.g. 25_) without renumbering everything.

Planned sequence (create these as each stage is designed, not all at once):

| Script | Stage | Purpose |
|--------|-------|---------|
| `10_load_counts.R`        | acquire   | Read `data/raw/GSE313307_raw_count.csv.gz` into a counts matrix; sanity-check dimensions vs the paper. |
| `20_clean_covariates.R`   | acquire   | Parse raw GEO metadata → tidy, correctly-typed covariate table (numeric PMI/TIN, factor sex/brain-bank/infection/diagnosis) → `data/processed/`. Load-bearing; has its own checkpoint questions. |
| `30_filter_expression.R`  | QC        | `filterByExpr` (edgeR); record how many genes survive and compare to the paper's 16,593. |
| `40_pca_diagnostics.R`    | structure | Normalise (vst/log-CPM), PCA, PC-vs-covariate association heatmap. The carrying diagnostic figure. |
| `50_deconvolution.R`      | composition | Estimate cell-type proportions (method TBD; the paper used CIBERSORT — consider an alternative for the audit). |
| `60_batch_sv.R`           | latent    | Surrogate variables / batch handling; protect the condition of interest. |
| `70_differential_expr.R`  | DE        | Nested models: unadjusted → +covariates → +composition. DESeq2 and/or limma-voom. |
| `80_compare_models.R`     | analysis  | Compare DE gene sets across models (UpSet, effect-size scatter); the actual finding. |
| `90_enrichment.R`         | enrichment| GSEA/ORA with length-bias awareness; annotation-bias caveats. |

> These filenames are a plan, not a commitment. Each script is designed at its
> stage gate (frame → decide → build → interrogate → record) before being written.
> Nothing here is auto-generated; each is written and defended by hand.
