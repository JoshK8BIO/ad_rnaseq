# ==============================================================================
# 50_Differential_Expression.R
# Performing lmFit -> eBayes 
# 
# ==============================================================================

# --- Libraries ----------------------------------------------------------------
library(ggplot2)
library(corrplot)
library(sva)
library(fastDummies)
library(edgeR)
library(dplyr)
library(here)
library(limma)

# --- Design -------------------------------------------------------------------
design <- model.matrix(
  ~ ad * infection +
    age +
    gender, 
  data = pheno_filtered
)

fit <- lmFit(lib_plate_corrected, design)
fit <- eBayes(fit)
colnames(fit)