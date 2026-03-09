# Shen2025_p23h-crispr

Code accompanying:

**Shen et al. (2025)** — *Neuron*

## Repository structure

| Folder | Description |
|--------|-------------|
| `screen_analysis/` | CRISPR screen processing pipeline and downstream analysis |

## screen_analysis

Analysis code for the genome-wide CRISPR screen in P23H retinal organoids. The pipeline processes raw gRNA sequencing reads into gene-level enrichment scores and integrates the results with single-cell and bulk RNA-seq expression data.

### gRNA counting pipeline

Scripts are executed via `ReadMapping.sh`, which submits each step to an LSF cluster with the appropriate Docker container.

| Script | Purpose |
|--------|---------|
| `ReadMapping.sh` | Master orchestration script — submits all pipeline steps to the cluster |
| `CRISPR_trim.sh` | Trims adapter/primer sequences from gRNA library reads using cutadapt |
| `CRISPR_count.sh` | Counts gRNA barcode abundances by calling `findBCs.pl` |
| `findBCs.pl` | Perl script that matches sequenced barcodes to the Brie gRNA reference library and tallies counts |
| `combined_brie.fa` | FASTA reference of all gRNA barcode sequences in the combined Brie library |

Enrichment analysis is performed with [DRUGZ](https://github.com/hart-lab/drugz) on the resulting count matrix.

### Bulk RNA-seq processing

Bulk RNA-seq data (mouse sorted rods from Hughes et al. 2017; human peripheral retina from Kim et al. 2019) is processed for cross-referencing CRISPR hit expression.

| Script | Purpose |
|--------|---------|
| `star_ref.sh` | Downloads reference genomes (human GRCh38, mouse mm10) and builds STAR indices |
| `star_map.sh` | Aligns paired-end RNA-seq reads with STAR |
| `samtools_index.sh` | Filters, sorts, and indexes BAM files with samtools |
| `HTseq_count.sh` | Quantifies gene-level expression counts with HTSeq |

### Downstream analysis and figures

| Script | Purpose |
|--------|---------|
| `Methods_finalplots.R` | Main analysis script — integrates DRUGZ results with scRNA-seq and bulk RNA-seq data to produce publication figures (heatmaps, rank plots, GSEA network, Gini/Lorenz curve) |
| `meltCDS_nothreshold.R` | Helper function for computing cell-type expression heatmaps with permutation-based enrichment statistics from monocle3 scRNA-seq data |

### Software dependencies

- **Read processing:** cutadapt, STAR 2.7.0f, samtools v1.9, HTSeq v0.11.2
- **Barcode counting:** Perl with PerlIO::gzip
- **Enrichment analysis:** [DRUGZ](https://github.com/hart-lab/drugz)
- **R packages:** monocle3, fgsea, ggplot2, ggrepel, igraph, ggraph, dplyr, gplots, viridis, ineq, org.Hs.eg.db, org.Mm.eg.db, Orthology.eg.db
