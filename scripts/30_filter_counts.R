library(edgeR)

# count_data_rounded <- round(raw_data)
genes_to_keep <- filterByExpr(raw_data, min.count=10, min.prop=0.8)
sum(genes_to_keep)
counts_filtered <- raw_data[genes_to_keep,]
dim(counts_filtered)
