#!/bin/bash
#
# ReadMapping.sh — Master orchestration script for the CRISPR screen and
#                  bulk RNA-seq processing pipelines.
#
# Submits each processing step to an LSF (bsub) cluster with the
# appropriate Docker container and resource allocation.
#
# Pipeline overview:
#   1. Trim adapter sequences from gRNA sequencing reads   (CRISPR_trim.sh)
#   2. Count gRNA barcode abundances                       (CRISPR_count.sh)
#   3. Identify enriched/depleted genes with DRUGZ         (drugz.py)
#   4. Build STAR genome indices for RNA-seq mapping        (star_ref.sh)
#   5. Align bulk RNA-seq reads with STAR                   (star_map.sh)
#   6. Filter, sort, and index BAM files                   (samtools_index.sh)
#   7. Quantify gene-level expression with HTSeq            (HTseq_count.sh)
#
# Dependencies:
#   cutadapt, Perl (IO::Gzip), STAR 2.7.0f, samtools v1.9, HTSeq v0.11.2,
#   DRUGZ (https://github.com/hart-lab/drugz)
# -------------------------------------------------------------------------

# --- CRISPR screen processing ---

# Step 1: Trim adapter/primer sequences from gRNA library sequencing reads
bsub -n 4 -R 'rusage[mem=1GB]' -o 'PR58' -J trim -a 'docker(kfdrc/cutadapt:latest)' bash CRISPR_trim.sh

# Step 2: Count gRNA barcodes against the combined Brie library reference
bsub -n 4 -R 'rusage[mem=1GB]' -o 'PR58' -J count -a 'docker(quay.io/biocontainers/perl-io-gzip:0.20--pl526h1341992_2)' bash CRISPR_count.sh

# Step 3: Run DRUGZ to identify enriched/depleted genes
#   -i : input gRNA count matrix (samples as columns)
#   -o : output file with per-gene enrichment statistics (normZ, p-values)
#   -c : control condition column name
#   -X : treatment condition column name
#   See https://github.com/hart-lab/drugz for details
python drugz.py -i gRNA.counts.txt -o out.txt -c P23H -X P23H.KD

# --- Bulk RNA-seq processing ---

# Step 4: Generate STAR genome indices (human GRCh38 and mouse mm10)
bsub -n 4 -R 'rusage[mem=50GB]' -a 'docker(mgibio/star:2.7.0f)' bash star_ref.sh

# Step 5: Align paired-end RNA-seq reads to genome with STAR
bsub -n 16 -R 'rusage[mem=100GB]' -a 'docker(mgibio/star:2.7.0f)' bash star_map.sh

# Step 6: Filter low-quality alignments, sort, and index BAM files
bsub -n 16 -R 'rusage[mem=50GB]' -a 'docker(biocontainers/samtools:v1.9-4-deb_cv1)' bash samtools_index.sh

# Step 7: Quantify gene-level expression counts with HTSeq
bsub -n 16 -R 'rusage[mem=50GB]' -a 'docker(biocontainers/htseq:v0.11.2-1-deb-py3_cv1)' bash HTseq_count.sh
