#!/bin/bash
#
# CRISPR_trim.sh — Trim adapter/primer sequences from gRNA library
#                  sequencing reads using cutadapt.
#
# Each gRNA construct contains a common vector-derived primer sequence
# (TTGTGGAAAGGACGAAACACCG) that may appear with variable upstream
# sequence depending on where sequencing begins.  Multiple -g adapters
# are specified to capture all observed offsets of this primer, ensuring
# the retained read begins at the 20-bp gRNA spacer.
#
# After trimming, reads are truncated to 20 bp (-l 20) to match the
# expected gRNA spacer length.
#
# Input:  Raw FASTQ files in ${expt_files}/raw_concat/ (*R1.fastq.gz)
# Output: Trimmed FASTQ files in ${expt_files}/trimmed/ (*.CORRECT.fastq.gz)
# -------------------------------------------------------------------------

cd $expt_files
mkdir trimmed
cd trimmed/

for r1 in ${expt_files}/raw_concat/*"R1.fastq.gz"; do

	sample=${r1/.R1.fastq.gz/};

	echo $r1
	echo $sample
	outtrim=${sample}.CORRECT.fastq.gz

	# Trim primer sequence (with variable upstream offsets) and keep
	# only the first 20 bp — the gRNA spacer sequence
	cutadapt -l 20 \
	-g TTGTGGAAAGGACGAAACACCG \
	-g CTTGTGGAAAGGACGAAACACCG \
	-g GCTTGTGGAAAGGACGAAACACCG \
	-g AGCTTGTGGAAAGGACGAAACACCG \
	-g CAACTTGTGGAAAGGACGAAACACCG \
	-g TGCACCTTGTGGAAAGGACGAAACACCG \
	-g ACGCAACTTGTGGAAAGGACGAAACACCG \
	-g GAAGACCCTTGTGGAAAGGACGAAACACCG \
	-o $outtrim $r1
done
