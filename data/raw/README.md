# data/raw/  — NEVER MODIFIED

Immutable inputs. Touched once (read by `10_`/`20_`), then frozen.

Expected contents (download here; gitignored, not committed):
- `GSE313307_raw_count.csv.gz`  — raw gene count matrix from GEO GSE313307
- raw sample metadata / series matrix from GEO (covariates in original messy form)

Provenance:
- GEO: https://www.ncbi.nlm.nih.gov/geo/query/acc.cgi?acc=GSE313307
- SRA (not used in this project): PRJNA1378909
- Paper: bioRxiv 2025.10.23.682825

If a file here ever needs "fixing", that fix belongs in a script that writes to
data/processed/ — not an edit here. Raw stays raw.
