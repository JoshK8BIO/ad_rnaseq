library(here)
raw_data <- read.csv(here("data","raw","GSE313307_raw_count.csv"), row.names=1, check.names=FALSE)
raw_data <- as.matrix(raw_data)

head(rownames(raw_data))
head(colnames(raw_data))

stopifnot(ncol(raw_data)==202) # 202 samples from original data
stopifnot(nrow(raw_data)>16593) # Unfiltered data should have more genes than filtered dataset
stopifnot(is.numeric(raw_data))
stopifnot((sum(duplicated(rownames(raw_data))))==0)

all(raw_data == round(raw_data)) # Check for integers, SALMON outputs fractions indicating multi-mapping
