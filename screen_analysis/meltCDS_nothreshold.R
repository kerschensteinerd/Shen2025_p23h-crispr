# meltCDS_nothreshold.R — Compute cell-type expression heatmaps with
#                         permutation-based enrichment statistics from
#                         scRNA-seq data (monocle3).
#
# This helper function is sourced by Methods_finalplots.R. It takes a
# monocle3 cell_data_set and a vector of genes of interest, then:
#
#   1. Normalizes expression to transcripts per 10k (TP10K)
#   2. Calculates mean expression per gene per cell type
#   3. Z-scores expression across cell types (row-wise)
#   4. Hierarchically clusters genes and cell types by correlation distance
#   5. Compares the number of cell-type-enriched genes (Z >= 1.5) to a
#      null distribution from random gene sets of equal size using
#      Fisher's exact test
#
# The expression threshold is set to 0.0 (no minimum cutoff) to capture
# lowly-expressed genes such as Uxt.
#
# Arguments:
#   cds.f      — monocle3 cell_data_set object
#   genevector — character vector of gene names to analyze
#   group.by   — column in pData(cds.f) defining cell type labels
#   normalize  — normalization factor (default 1000; TP10K uses 10000)
#   null.rpts  — number of random permutations for null distribution
#
# Returns a list with:
#   z          — list(data, Rowv, Colv): Z-scored matrix + dendrograms
#   celltypes  — cell type labels
#   scores     — number of enriched genes (Z >= 1.5) per cell type
#   z.null     — Z-scored matrix for the last null permutation
#   scores.null — data.frame of enrichment scores across all permutations
#   oe         — data.frame: log2(odds ratio) and Fisher's exact test p-values
# -------------------------------------------------------------------------

meltCDS.heatmap <- function(cds.f, genevector, group.by, normalize, null.rpts) {


##########
### Helper functions for hierarchical clustering

# Correlation-based distance metric
distCor <- function(x) as.dist(1-cor(x))

  # Z-score and cluster a matrix
  zClust <- function(x, scale="row", zlim=c(-3,3), method="average") {
    if (scale=="row") z <- t(scale(t(x)))
    if (scale=="col") z <- scale(x)
    z <- pmin(pmax(z, zlim[1]), zlim[2])  # Clamp Z-scores to [-3, 3]
    hcl_row <- hclust(distCor(t(z)), method=method)
    hcl_col <- hclust(distCor(z), method=method)
    return(list(data=z, Rowv=as.dendrogram(hcl_row), Colv=as.dendrogram(hcl_col)))
  }

  print("Calculating normalized expression values")

# Normalize raw counts to TP10K (transcripts per 10,000)
colsums<-Matrix::colSums(exprs(cds.f))
dat.corrected.matrix<-t(t(exprs(cds.f))/colsums)*10000
fData(cds.f)$mean_expr<-Matrix::rowMeans(dat.corrected.matrix)
rownames(dat.corrected.matrix) <- fData(cds.f)$gene_short_name
colnames(dat.corrected.matrix) <- pData(cds.f)[[group.by]]

# Calculate mean expression per gene per cell type
res1 <- vapply(unique(colnames(dat.corrected.matrix)), function(x)
  Matrix::rowMeans(dat.corrected.matrix[,colnames(dat.corrected.matrix)== x,drop=FALSE], sparseResult = FALSE, na.rm = FALSE),
  numeric(nrow(dat.corrected.matrix)) )

##
print(res1[1:5,1:5])

# Free memory from large sparse matrix
rm(dat.corrected.matrix)

# Keep genes expressed in at least one cell type (threshold = 0.0)
expressed <- res1[apply(res1[, -1], MARGIN = 1, function(x) any(x > 0.0)), ]

###########
# Subset to genes of interest and compute Z-scores + clustering
print("Testing gene set")
hits <- expressed[rownames(expressed) %in% genevector,]

z <- zClust(as.matrix(hits))
celltypes <- colnames(hits)

# Count enriched genes per cell type (Z-score >= 1.5 threshold)
scores <- sapply(colnames(z$data),function(x){sum((z$data[,x]) >= 1.5)})
size <- nrow(z$data)
print(scores)

null.df <- data.frame(scores)




###############
# Generate null distribution by permutation
# Randomly sample gene sets of equal size and compute enrichment scores
print("Randomly permuting null sets...")
for (n in 1:null.rpts){
  expressed.size <- expressed[sample(nrow(expressed), size),]

  size.null <- nrow(expressed.size)
  z.null <- zClust(as.matrix(expressed.size))

  # Count enriched genes per cell type in null set
  scores.null.string <- sapply(colnames(z.null$data),function(x){sum((z.null$data[,x]) >= 1.5)})
  null.df <- cbind(null.df, scores.null.string)
}
print(null.df)



##########
# Compare observed enrichment to null using Fisher's exact test
print("Final calculations")
avg.null <- rowMeans(null.df[2:null.rpts])

oe <- data.frame(cbind(scores, avg.null))
colnames(oe) <- c("hits", "null.hits")
# Log2 odds ratio: positive values indicate more enrichment than expected
oe$oe <- log((scores+1)/(avg.null+1),2)
oe$pvals <- 1
f <- function(x, output) {
  hit.count <- x[1]
  null.count <- x[2]
  hit.false <- size - hit.count
  null.false <- size - null.count
  # 2x2 contingency table for Fisher's exact test
  fisher <- matrix(c(hit.count, null.count, hit.false, null.false), nrow=2, ncol=2)
  print(fisher)
  fishing <- fisher.test(fisher)
  return(fishing$p.value)
}
oe$pvals <- apply(oe, 1, f)



# Return all results
listreturn <- list(z=z, celltypes=celltypes, scores=scores, z.null=z.null, scores.null=null.df, oe=oe)
return(listreturn)

#to plot output
#library(gplots)
#library(RColorBrewer)
#library(viridis)

#png(filename = "heatmap.MLL1.down_rowscale.png", width = 5, height=20, units = "in", res = 300)
#heatmap.2(z$data, trace='none', col=viridis(256), Rowv=z$Rowv, Colv=z$Colv, cexCol = 1, margins=c(5,5), keysize=1, lhei=c(0.5,4), lwid=c(2,3.5), labCol = celltypes)
#dev.off()
}
