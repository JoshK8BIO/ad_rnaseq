# ==============================================================================
# 40_normalization_PCA.R
# TMM normalization, PCA diagnostics, and sequential ComBat
# (library size, then plate) to remove technical variation.
# ==============================================================================

# --- Libraries ----------------------------------------------------------------
library(ggplot2)
library(corrplot)
library(sva)
library(fastDummies)
library(edgeR)
library(dplyr)
library(here)

# --- Reload upstream intermediates --------------------------------------------
pheno_filtered <- readRDS(here("data","processed","covariates_clean.rds"))

# --- TMM Normalization -> log2-CPM --------------------------------------------
dge <- DGEList(counts_filtered) # edgeR's object of our matrix
dge <- normLibSizes(dge, method="TMM") # Calculate normalization factors per sample
normalized_counts <- cpm(dge, log=TRUE) # log2cpm normalized matrix

# Quality Checks
stopifnot(all(is.finite(normalized_counts)))
dim(normalized_counts)
range(normalized_counts)

# --- Build numerical covariate table for correlation ---------------------------
pheno_filtered_numeric <- pheno_filtered
pheno_filtered_numeric$ad <- as.numeric(levels(pheno_filtered$ad))[pheno_filtered$ad]
pheno_filtered_numeric$infection <- as.numeric(levels(pheno_filtered$infection))[pheno_filtered$infection]
pheno_filtered_numeric$gender <- as.numeric(ifelse(pheno_filtered$gender=="M",0,1))
pheno_filtered_numeric$group <- NULL
pheno_filtered_numeric <- dummy_cols(pheno_filtered_numeric, select_columns = "plate")
pheno_filtered_numeric$plate <- NULL
pheno_filtered_numeric <- pheno_filtered_numeric %>% 
  mutate(across(c("plate_1", "plate_2", "plate_3"), as.numeric))

# --- First PCA of all variables - what drives variation? ----------------------
pca_pre <- prcomp(t(normalized_counts), scale.=TRUE, center=TRUE, rank.=10)
scores_pre <- as.data.frame(pca_pre$x)

cor_pre <- cor(scores_pre, pheno_filtered_numeric)
corrplot(cor_pre, title="PC vs covariate pre-correction")

# --- ComBat pass 1: removes library-size effect -------------------------------
# Library size is continuous, combat needs categorical batch, so bin into quartiles
lib_size <- pheno_filtered$library_size
lib_quant <- cut(lib_size,
                 breaks = quantile(lib_size, probs=0:4/4),
                 labels = 1:4,
                 include.lowest = TRUE)
lib_quant <- as.factor(lib_quant)
stopifnot(!any(is.na(lib_quant)))
table(lib_quant)

# Run ComBat on binned values
lib_corrected <- ComBat(dat=normalized_counts, batch=lib_quant)
stopifnot(all(is.finite(lib_corrected)))

# PCA Check
pca_lib <- prcomp(t(lib_corrected), scale.=TRUE, center=TRUE, rank.=10)
scores_lib <- as.data.frame(pca_lib$x)
cor_lib <- cor(scores_lib, pheno_filtered_numeric)
corrplot(cor_lib, title="PC vs Covariate after Library Size Correction")

# --- ComBat pass 2: removes library-size effect -------------------------------
lib_plate_corrected <- ComBat(dat=lib_corrected, batch=pheno_filtered$plate)
stopifnot(all(is.finite(lib_plate_corrected)))

# PCA Check
pca_lib_plate <- prcomp(t(lib_plate_corrected), scale.=TRUE, center=TRUE, rank.=10)
scores_lib_plate <- as.data.frame(pca_lib_plate$x)
cor_lib_plate <- cor(scores_lib_plate, pheno_filtered_numeric)
corrplot(cor_lib_plate, title="PC vs Covariate after Library Size and Plate Correction")

# --- Does Disease separate anymore after correction? --------------------------
df_ad <- data.frame(PC1 = scores_lib_plate$PC1,
                    PC2 = scores_lib_plate$PC2,
                    ad = pheno_filtered$ad)
ggplot(df_ad, aes(PC1, PC2, color = ad)) +
  geom_point(size=3) +
  stat_ellipse() +
  theme_minimal() +
  labs(title="PCA (batch-corrected), colored by AD", color = "AD")

# --- Save Data ----------------------------------------------------------------
saveRDS(lib_plate_corrected, here("data","processed","lib_plate_corrected.rds"))
saveRDS(pheno_filtered, here("data","processed","covariates_clean.rds"))

