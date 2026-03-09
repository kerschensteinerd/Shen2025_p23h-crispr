#!/bin/bash
#
# HTseq_count.sh — Quantify gene-level expression from aligned RNA-seq
#                  BAM files using HTSeq.
#
# Counts reads overlapping annotated genes in the mouse genome
# (GENCODE vM25 / GRCm38) and outputs per-gene counts with both
# Ensembl gene ID and gene symbol.
#
# Options:
#   -r pos   : reads are position-sorted
#   -s no    : unstranded library
#   -f bam   : input format
#   --additional-attr=gene_name : include gene symbol in output
#
# Input:  Sorted BAM files from samtools_index.sh (*.STAR.clean.sort.bam)
# Output: Gene count tables (*.htseq.txt) with columns:
#         ensembl_id, gene_name, read_count
# -------------------------------------------------------------------------

MKL_NUM_THREADS=8

export PATH=/act/Anaconda3-2.3.0/bin:${PATH}

for cleansort in ${expt_files}/trimmed/*STAR.clean.sort.bam; do
	echo $cleansort

	outcount=${cleansort%%.sort*}.htseq.txt

	htseq-count -r pos -s no --additional-attr=gene_name -f bam $cleansort /scratch1/fs1/p.ruzycki/GRCm38/gencode.vM25.primary_assembly.annotation.gtf > $outcount

done
