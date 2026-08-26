library(GEOquery)
library(dplyr)

## Get the covariate data (age, sex, diseased)
gse <- getGEO("GSE313307", GSEMatrix=TRUE, getGPL=FALSE)
pheno <- pData(phenoData(gse[[1]]))
colnames(pheno)
head(pheno)

## Match the sample order between the covariate and gene matrix (10_load_counts.R)
meta_ID <- sub("Library name: ", "", pheno$description) # get meta IDs
length(intersect(meta_ID, colnames(raw_data))) # how many IDs match
setdiff(colnames(raw_data), meta_ID) # in raw counts but not meta
setdiff(meta_ID, colnames(raw_data)) # in meta but not raw counts
rownames(pheno) <- meta_ID # add row names
pheno_aligned <- pheno[colnames(raw_data),] # match pheno matrix to raw count data row order

## Filter for the desired covariates
pheno_filtered <- pheno_aligned[,c(46,47,48,49,50,51,52,53)]
stopifnot(all(colnames(pheno_filtered)%in%colnames(pheno)))
pheno_filtered <- rename(pheno_filtered,
                           "ad" = "ad:ch1",
                           "age" = "age:ch1",
                           "batch" = "extraction batch:ch1",
                           "gender" = "gender:ch1",
                           "infection" = "infection:ch1",
                           "library_size" = "library size:ch1",
                           "group" = "sample group:ch1",
                           "plate" = "sequencing plate_number:ch1")
numeric_cols <- c("age", "library_size")
factor_cols <- c("ad", "batch", "gender", "infection", "group", "plate")
pheno_filtered[numeric_cols] <- lapply(pheno_filtered[numeric_cols], as.numeric)
pheno_filtered[factor_cols] <- lapply(pheno_filtered[factor_cols], as.factor)
stopifnot(all(rownames(pheno_filtered)==colnames(raw_data)))
str(pheno_filtered)
sum(is.na(pheno_filtered))
table(pheno_filtered$batch) # Check samples in each batch
table(pheno_filtered$batch, pheno_filtered$ad) # Check ad samples in each batch, lots of batches are biased
pheno_filtered$batch <- NULL
table(pheno_filtered$plate, pheno_filtered$ad)

saveRDS(pheno_filtered, here("data","processed","covariates_clean.rds"))
