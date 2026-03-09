#!/bin/bash
#
# samtools_index.sh — Filter, sort, and index BAM files produced by STAR.
#
# Removes low-quality and problematic alignments, then sorts and indexes
# the resulting BAM files for downstream gene quantification with HTSeq.
#
# Filtering flags:
#   -F 1540 (single-end): remove unmapped, failing QC, duplicate, secondary
#   -F 1548 (paired-end): additionally removes reads with unmapped mate
#   -q 30:  minimum mapping quality
#
# Input:  Unsorted BAM files from star_map.sh (*_Aligned.out.bam)
# Output: Filtered, sorted, indexed BAM files (*.STAR.clean.sort.bam)
#         Alignment statistics (flagstat output)
# -------------------------------------------------------------------------

for bam in ${expt_files}/trimmed/*_Aligned.out.bam; do
	echo $bam
	cleansort=${bam/_Aligned.out.bam/}.STAR.clean.sort.bam;
	echo $cleansort

	# Filter and sort — use -F 1548 for paired-end (human) or
	# -F 1540 for single-end (mouse Hughes et al. data)
#paired for human data#	samtools view -F 1548 -q 30 -bSu $bam | samtools sort -o $cleansort
	#Hughes data SE, need different cleaning parameters
	samtools view -F 1540 -q 30 -bSu $bam | samtools sort -o $cleansort

	# Build BAM index for random access
	samtools index $cleansort

	# Print alignment summary statistics
	samtools flagstat $cleansort

done
