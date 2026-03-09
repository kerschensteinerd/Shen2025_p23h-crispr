#!/bin/bash
#
# star_ref.sh — Download reference genomes and build STAR indices for
#               RNA-seq read alignment.
#
# Builds genome indices for two species:
#   - Human (GRCh38, GENCODE release 47)
#   - Mouse (mm10, UCSC)
#
# These indices are used by star_map.sh for aligning bulk RNA-seq reads.
#
# Output: STAR genome index directories for each species
# -------------------------------------------------------------------------

cd /scratch1/fs1/p.ruzycki

# --- Human genome (GRCh38) ---
mkdir GRCh38
cd GRCh38

# Download primary assembly genome and gene annotation from GENCODE
wget https://ftp.ebi.ac.uk/pub/databases/gencode/Gencode_human/release_47/GRCh38.primary_assembly.genome.fa.gz
wget https://ftp.ebi.ac.uk/pub/databases/gencode/Gencode_human/release_47/gencode.v47.primary_assembly.annotation.gtf.gz
gunzip *.gz

# Build STAR index for human genome
STAR  --runMode genomeGenerate --runThreadN 4 --genomeDir ./ --genomeFastaFiles GRCh38.primary_assembly.genome.fa --sjdbGTFfile gencode.v47.primary_assembly.annotation.gtf


# --- Mouse genome (mm10) ---
mkdir mm10
cd mm10

# Download genome sequence and gene annotation from UCSC
wget https://hgdownload.cse.ucsc.edu/goldenPath/mm10/bigZips/mm10.fa.gz
wget https://hgdownload.cse.ucsc.edu/goldenPath/mm10/bigZips/genes/mm10.fa.gz

# Build STAR index for mouse genome
STAR  --runMode genomeGenerate --runThreadN 4 --genomeDir ./ --genomeFastaFiles mm10.fa --sjdbGTFfile mm10.fa
