# Methods_finalplots.R — Downstream analysis and figure generation for the
#                       P23H CRISPR screen.
#
# This script integrates DRUGZ screen results with transcriptomic data
# (scRNA-seq and bulk RNA-seq) to produce publication figures:
#
#   1. Cell-type expression heatmap of top CRISPR hits using Macosko et al.
#      retina scRNA-seq data (monocle3)
#   2. Mouse rod expression rank plot (Hughes et al. sorted rod bulk RNA-seq)
#   3. Human retina expression rank plot (Kim et al. 2019 peripheral retina
#      bulk RNA-seq) with mouse-to-human ortholog mapping
#   4. GSEA pathway-gene network visualization
#   5. Gini coefficient / Lorenz curve for gRNA library representation
#      (Supplemental Figure 2A)
#
# Input files:
#   - drugz.P23H.output.txt          : DRUGZ enrichment results
#   - macosko_3beta.RData             : Macosko et al. scRNA-seq (monocle3 CDS)
#   - rod_a/b/c.STAR.clean.htseq.txt : Mouse sorted rod HTSeq counts
#   - C_ret.STAR.clean.htseq.txt     : Human retina HTSeq counts
#   - GSEA .tsv result files for selected pathways
#
# Output files:
#   - heatmap.drugz_macosko_hits_nocut.pdf
#   - MouseRod_expression.pdf
#   - Human_expression.pdf
#   - GSEA_Pathways_and_Genes.tiff
#   - gini_test_pre.eps
# -------------------------------------------------------------------------

library(fgsea)
library(ggplot2)
library(ggrepel)
library(ggplot2)
library(ggrepel)



##### Section 1: Cell-type expression heatmap using Macosko et al. scRNA-seq ####

# Load pre-processed Macosko et al. Drop-seq retina data as a monocle3
# cell_data_set object
load("macosko_3beta.RData")

options(warn=-1) # turn off warning message globally
suppressMessages(library(reticulate))
suppressMessages(library(devtools))
suppressMessages(library(monocle3))
suppressMessages(library(flexclust))
suppressMessages(library(mcclust))
library("VGAM", lib.loc="/Library/Frameworks/R.framework/Versions/3.5/Resources/library")
library(reshape)
library(reticulate)
import("louvain")

# Verify UMAP embedding
plot_cells(cds)

library(RColorBrewer)
library(spocc)
library(rgl)

# Load DRUGZ results and extract top 20 hits (most negative normZ = strongest depletion)
guides <- read.table("/Volumes/p.ruzycki/Active/Collaborations/Kerschensteiner/CRISPR/20230216_PR58_MGI/drugz.P23H.output.txt", header=TRUE)
guides <- guides[order(guides$normZ),]
hits <- guides$GENE[1:20]

library(gplots)
library(RColorBrewer)
library(viridis)
source("/Volumes/dovs/Ruzycki_Lab/scripts/meltCDS_nothreshold.R") #changed for revision of paper from  original

# Generate Z-scored expression heatmap of top 20 CRISPR hits across
# retinal cell types, with permutation-based enrichment statistics
genes <- as.vector(hits)
output <- meltCDS.heatmap(cds.f = cds, genevector = genes, group.by = "assigned_cell_type", normalize = 1000, null.rpts = 10)

pdf("heatmap.drugz_macosko_hits_nocut.pdf")
heatmap.2(output$z$data, trace='none', col=colorRampPalette(c("#ff9600", "white", "#00b919"))(21), Rowv=output$z$Rowv, Colv=output$z$Colv, cexCol = 1, margins=c(15,15), keysize=1, lhei=c(1,4), lwid=c(1,3.5), density.info = 'none', key.title = "Row Z")
dev.off()



##### Section 2: Bulk RNA-seq expression analysis ####

# Cross-reference top 20 CRISPR hits with bulk RNA-seq expression in
# mouse sorted rods and human retina
library(ggplot2)
library(ggrepel)

guides <- read.table("/Volumes/p.ruzycki/Active/Collaborations/Kerschensteiner/CRISPR/20230216_PR58_MGI/drugz.P23H.output.txt", header=TRUE)
guides <- guides[order(guides$normZ),]
hits <- guides$GENE[1:20]
# Include alternate gene symbols for genes renamed since the Brie library
# was constructed (Ufd1l -> Ufd1, H1f1 -> H1-1)
hits <- c(hits, "Ufd1", "H1f1")


# Set up ortholog mapping (mouse <-> human) using Bioconductor annotation DBs
if (!require("BiocManager", quietly = TRUE))
  install.packages("BiocManager")

BiocManager::install("org.Hs.eg.db")
BiocManager::install("org.Mm.eg.db")
BiocManager::install("Orthology.eg.db")
library(org.Hs.eg.db)
library(org.Mm.eg.db)
library(Orthology.eg.db)

# mapIt() — Map mouse gene symbols to human orthologs
#   mouseids : vector of mouse gene symbols
#   Returns data.frame with mouse symbol, Entrez IDs, and human symbol
mapIt <- function(mouseids, horg, morg, orth){
  mouseg <- mapIds(morg, mouseids, "ENTREZID", "SYMBOL")
  mapped <- select(orth, mouseg, "Homo_sapiens","Mus_musculus")
  names(mapped) <- c("Mus_egid","Homo_egid")
  husymb <- select(horg, as.character(mapped[,2]), "SYMBOL","ENTREZID")
  return(data.frame(Mus_symbol = mouseids,
                    mapped,
                    Homo_symbol = husymb[,2]))
}

mapIt(head(keys(org.Mm.eg.db, "SYMBOL"), 20), org.Hs.eg.db, org.Mm.eg.db, Orthology.eg.db)

# Map top hits and all screen genes to human orthologs
hits.human <- mapIt(hits, org.Hs.eg.db, org.Mm.eg.db, Orthology.eg.db)

all.human <- mapIt(guides$GENE, org.Hs.eg.db, org.Mm.eg.db, Orthology.eg.db)



#### Section 2A: Mouse sorted rod expression (Hughes et al. 2017) ####

# Load HTSeq count files from 3 biological replicate sorted rod samples
a <- read.table("rod_a.STAR.clean.htseq.txt", sep="\t")
b <- read.table("rod_b.STAR.clean.htseq.txt", sep="\t")
c <- read.table("rod_c.STAR.clean.htseq.txt", sep="\t")
colnames(a) <- c("ens.id","gene_name", "a")
colnames(b) <- c("ens.id","gene_name", "b")
colnames(c) <- c("ens.id","gene_name", "c")
mouse <- cbind(a, b$b, c$c)

# Remove HTSeq summary rows and normalize to CPM -> log2(CPM+1)
mouse <- mouse[!mouse$ens.id %in% c("__ambiguous","__no_feature"),]
mouse$a.cpm <- mouse$a/(sum(mouse$a)/1000000)
mouse$b.cpm <- mouse$b/(sum(mouse$b)/1000000)
mouse$c.cpm <- mouse$c/(sum(mouse$c)/1000000)
mouse$count <- (mouse$a.cpm + mouse$b.cpm + mouse$c.cpm)/3
mouse$count <- log(mouse$count+1,2)
mouse$rank <- rank(mouse$count)

# Subset to genes of interest
interest <- mouse[mouse$gene_name %in% hits,]
brie <- mouse[mouse$gene_name %in% c(guides$GENE, "Ufd1", "H1f1"),]
pvalsig <- mouse[mouse$gene_name %in% guides[guides$pval_synth <= 0.05,]$GENE,]
boxplot(mouse$count, brie$count, interest$count)

library(dplyr)
library(forcats)
library(ggExtra)

a <- data.frame(count = mouse$count, group='all genes')
b <- data.frame(count = brie$count, group='all gRNA')
c <- data.frame(count = pvalsig$count, group='all sig')
d <- data.frame(count = interest$count, group='top 20')

combined_df <- bind_rows(a, b, c, d)
combined_df$group <- fct_relevel(combined_df$group, "all genes", "all gRNA", "all sig", "top 20")

# Rank plot: all screen genes (gray) with top 20 hits highlighted (orange)
brie$rank <- rank(brie$count)
interest <- brie[brie$gene_name %in% hits,]

ggplot() +
  geom_point(data=brie, aes(x=rank, y=count), color="gray", size=0.2, shape=1) +
  geom_point(data=interest, aes(x=rank, y=count), color="#FF9600", size=0.5, shape=1) +
  geom_hline(yintercept=-3, linetype="dashed", color = "gray50", linewidth=0.2) +
  ylim(0,15.5) + xlab("Gene Rank") + ylab("Mouse Rod Expression [log2(CPM+1)]") + theme_classic() +
  theme(plot.margin = unit(c(1,1,1,1), "cm")) +
  geom_text_repel(data=interest, aes(x=rank, y=count), color="#FF9600", size=2,
                  label=interest$gene_name,  max.overlaps = 20 , fontface = "italic",
                  force             = 0.1,
                  nudge_x           = 50,
                  hjust             = 0,
                  segment.size = 0.4, box.padding = 0.8)
ggsave("/Volumes/p.ruzycki/Active/Collaborations/Kerschensteiner/CRISPR/20230216_PR58_MGI/MouseRod_expression.pdf", width = 8, height = 4)



#### Section 2B: Human retina expression (Kim et al. 2019) ####

# Load human peripheral retina HTSeq counts and normalize
human <- read.table("C_ret.STAR.clean.htseq.txt", sep="\t")
colnames(human) <- c("ens.id","gene_name", "count")
human <- human[!human$ens.id %in% c("__ambiguous","__no_feature"),]
human$count <- human$count/(sum(human$count)/1000000)
human$count <- log(human$count+1,2)
human$rank <- rank(human$count)

# Use ortholog-mapped human gene symbols to identify hits
interest <- human[human$gene_name %in% hits.human$Homo_symbol,]
brie <- human[human$gene_name %in% c(all.human$Homo_symbol, "UFD1", "H1-1"),]
pvalsig <- human[human$gene_name %in% (all.human[all.human$Mus_symbol %in% guides[guides$pval_synth <= 0.05,]$GENE,]$Homo_symbol),]
boxplot(human$count, brie$count, interest$count)

library(dplyr)
library(forcats)
library(ggpubr)
a <- data.frame(count = human$count, group='all.genes')
b <- data.frame(count = brie$count, group='all gRNA')
c <- data.frame(count = pvalsig$count, group='all sig')
d <- data.frame(count = interest$count, group='top 20')
combined_df <- bind_rows(a, b, c, d)
combined_df$group <- fct_relevel(combined_df$group, "all.genes", "all gRNA", "all sig", "top hits")

# Rank plot: human orthologs of screen genes with top 20 highlighted
brie$rank <- rank(brie$count)
interest <- brie[brie$gene_name %in% interest$gene_name,]

p <- ggplot() +
  geom_point(data=brie, aes(x=rank, y=count), color="gray", size=0.2, shape=1) +
  geom_point(data=interest, aes(x=rank, y=count), color="#FF9600", size=0.5, shape=1) +
  geom_hline(yintercept=-3, linetype="dashed", color = "gray50", linewidth=0.2) +
  ylim(0,15.5) + xlab("Gene Rank") + ylab("Human Retina Expression [log2(CPM+1)]") + theme_classic() +
  theme(plot.margin = unit(c(1,1,1,1), "cm")) +
  geom_text_repel(data=interest, aes(x=rank, y=count), color="#FF9600", size=2,
                  label=interest$gene_name,  max.overlaps = 20 , fontface = "italic",
                  force             = 0.1,
                  nudge_x           = 50,
                  hjust             = 0,
                  segment.size = 0.4, box.padding = 0.8)
p
ggsave("/Volumes/p.ruzycki/Active/Collaborations/Kerschensteiner/CRISPR/20230216_PR58_MGI/Human_expression.pdf", p, width = 8, height = 4)



##### Section 3: GSEA pathway-gene network analysis ####

library(readr)
library(dplyr)
library(purrr)
library(igraph)
library(ggraph)
library(tibble)

file_path <- "/path/drugz.P23H.output.txt"
data <- read.delim(file_path, stringsAsFactors = FALSE)

# Rank all genes by DRUGZ normZ score for Gene Set Enrichment Analysis
ranked_genes <- data %>%
    arrange(desc(normZ)) %>%
    dplyr::select(GENE, normZ)

write.table(ranked_genes, "K_CRISPR_ranked_gene_list.rnk", sep = "\t", row.names = FALSE, col.names = FALSE, quote = FALSE)

# Load gene-level GSEA results for two selected enriched pathways
file1 <- "/path/GOMF_ATPASE_COUPLED_ION_TRANSMEMBRANE_TRANSPORTER_ACTIVITY.tsv"
file6 <- "/path/REACTOME_INSULIN_RECEPTOR_RECYCLING.tsv"

df1 <- read_tsv(file1)
df6 <- read_tsv(file6)

# Retain only core enrichment genes (genes driving the enrichment signal)
df1_filtered <- df1[df1$`CORE ENRICHMENT` == "Yes", ]
df6_filtered <- df6[df6$`CORE ENRICHMENT` == "Yes", ]

dataframes <- list(
  GOMF_ATPASE_COUPLED_ION_TRANSMEMBRANE_TRANSPORTER_ACTIVITY = df1_filtered,
  REACTOME_INSULIN_RECEPTOR_RECYCLING = df6_filtered
)

# Build bipartite network: pathways <-> core enrichment genes
network_data <- map_df(names(dataframes), function(name) {
  dataframes[[name]] %>%
    select(SYMBOL) %>%
    mutate(Pathway = name)
})

edges <- network_data %>%
  rename(to = SYMBOL, from = Pathway)

nodes <- tibble(name = unique(c(edges$from, edges$to)), type = ifelse(name %in% names(dataframes), "Pathway", "gene"))

graph <- graph_from_data_frame(d = edges, vertices = nodes, directed = FALSE)

ggraph(graph, layout = "stress") + geom_edge_link(alpha = 0.5, color = "grey70") + geom_node_point(aes(color = type, size = type)) + theme_void()

# Identify genes shared between both pathways (overlapping nodes)
gene_counts <- edges %>%
  group_by(to) %>%
  summarize(pathway_count = n())

nodes <- nodes %>%
  left_join(gene_counts, by = c("name" = "to")) %>%
  mutate(type = case_when(type == "Pathway" ~ "Pathway", pathway_count >= 2 ~ "Overlapping Genes", TRUE ~ "Unique Genes"))

graph <- graph_from_data_frame(d = edges, vertices = nodes, directed = FALSE)

ggraph(graph, layout = "stress") + geom_edge_link(alpha = 0.6, color = "grey60") + geom_node_point(aes(color = type, size = type), show.legend = TRUE) + scale_color_manual(values = c("Pathway" = "black", "Overlapping Genes" = "green3", "Unique Genes" = "orange1")) +theme_void()

ggsave("GSEA_Pathways_and_Genes.tiff", width = 10, height = 6, dpi = 300, bg = "white", compression = "lzw")



##### Section 4: Supplemental Figure 2A — gRNA library representation ####

# Gini coefficient and Lorenz curve to assess uniformity of gRNA
# representation in the library (pre-selection)
library(ineq)

setEPS()
postscript("gini_test_pre.eps")
plot(Lc({barcode.count.matrix}),col=rgb(255,150,0, maxColorValue=255),lwd=2, main = "Pre")
dev.off()
