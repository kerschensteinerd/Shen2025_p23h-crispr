#!/bin/bash
#
# CRISPR_count.sh — Count gRNA barcode abundances from trimmed reads
#                   by matching against the Brie library reference.
#
# Calls findBCs.pl on each trimmed FASTQ to count exact 20-bp matches
# to the combined Brie gRNA library (combined_brie.fa).
#
# Input:  Trimmed FASTQ files (*.CORRECT.fastq.gz) from CRISPR_trim.sh
# Output: Per-sample count files (<sample>counts.txt)
#         Per-sample unmatched reads  (<sample>nomatch.txt)
# -------------------------------------------------------------------------

# Set locale to avoid Perl warnings on some cluster environments
export LANGUAGE=en_US.UTF-8
export LC_ALL=en_US.UTF-8
export LANG=en_US.UTF-8
export LC_CTYPE=en_US.UTF-8

for r1 in ${expt_files}/raw_concat/*".CORRECT.fastq.gz"; do
	sample=${r1/.CORRECT.fastq.gz/};

	echo $r1
	echo $sample
	# Arguments: <fastq> <barcode reference FASTA> <barcode length> <output prefix>
	perl findBCs.pl $r1 combined_brie.fa 20 $sample

done
