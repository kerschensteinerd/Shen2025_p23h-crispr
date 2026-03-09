#!/bin/bash
#
# star_map.sh — Align paired-end bulk RNA-seq reads to a reference genome
#               using STAR.
#
# Loads the genome index into shared memory for efficiency, then aligns
# each sample's paired-end reads (R1/R2).  Produces unsorted BAM files
# for downstream processing with samtools and HTSeq.
#
# Input:  Trimmed paired-end FASTQ files (*R1_val_1.fq.gz / *R2_val_2.fq.gz)
# Output: Unsorted BAM files (*_Aligned.out.bam)
# -------------------------------------------------------------------------

cd $expt_files
mkdir alignedbam_rna
cd alignedbam_rna

# Pre-load genome index into shared memory (run once before alignment loop)
# Uncomment the appropriate species:
#for mouse
STAR --genomeDir /mm10/ --runThreadN 16 --genomeLoad LoadAndExit --outFileNamePrefix ${expt_files}/alignedbam_rna/load
#for human
STAR --genomeDir /GRCh38/ --runThreadN 16 --genomeLoad LoadAndExit --outFileNamePrefix ${expt_files}/alignedbam_rna/load

# Align each sample's paired-end reads
for r1 in ${expt_files}/trimmed/*R1_val_1.fq.gz; do
	sample=${r1/R1_val_1.fq.gz/};
	r2=${r1/R1_val_1.fq.gz/}R2_val_2.fq.gz;
	echo $r1
	echo $r2
	echo $sample
	STAR --genomeDir /genome/  --runThreadN 16 --genomeLoad LoadAndKeep --outSAMtype BAM Unsorted --limitBAMsortRAM 20000000000 --readFilesCommand zcat --readFilesIn $r1 $r2 --outFileNamePrefix $sample
done

# Remove genome from shared memory after all samples are aligned
STAR --genomeDir /genome/ --runThreadN 16 --genomeLoad Remove --outFileNamePrefix ${expt_files}/alignedbam_rna/load
