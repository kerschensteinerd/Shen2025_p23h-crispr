#!/usr/bin/perl
#
# findBCs.pl — Match sequenced barcodes to a known gRNA reference library
#              and count the abundance of each barcode.
#
# This script is the core counting step for the CRISPR screen analysis.
# It reads a FASTA-formatted reference library of gRNA barcode sequences,
# then streams through a gzip-compressed FASTQ file of trimmed reads,
# extracting the first N bases of each read and looking up exact matches
# in the reference.
#
# Usage:
#   perl findBCs.pl <fastq.gz> <reference.fa> <barcode_length> <output_prefix>
#
# Arguments:
#   fastq.gz       — Gzipped FASTQ of trimmed reads (output of CRISPR_trim.sh)
#   reference.fa   — FASTA file of gRNA barcodes (e.g., combined_brie.fa)
#                    Header format: >GeneName_BarcodeSequence
#   barcode_length — Length of barcode to extract from each read (20 for Brie)
#   output_prefix  — Prefix for output files
#
# Output:
#   <prefix>counts.txt  — Tab-delimited: gene_name, barcode_sequence, count
#   <prefix>nomatch.txt — Reads that did not match any barcode in the library
#
# Also prints to STDOUT: total barcodes loaded, matched reads, unmatched reads.
# -------------------------------------------------------------------------

use strict;
use PerlIO::gzip;

# Require exactly 4 command-line arguments
if (@ARGV != 4) {
    die "\nUsage: perl countBCs.pl <fastq> <BCs> <BC length> <outfiles prefix>\n\n";
}

###### Variable initialization ######

my $fastq = $ARGV[0];       # Input FASTQ (gzipped)
my $bcs = $ARGV[1];         # Barcode reference FASTA
my $length = $ARGV[2];      # Barcode length to extract
my $prefix = $ARGV[3];      # Output file prefix
my $outfile = $prefix . 'counts.txt';
my $nooutfile = $prefix . 'nomatch.txt';
my $counter = 0;
my @linesplit;
my %greenhash;               # Hash: barcode_seq => [count, gene_name]
my $linemark = 0;
my $zero = 0;

my $matchedseq = 0;
my $unmatched = 0;

# --- Load barcode reference library into hash ---
# FASTA format: header line ">GeneName_BarcodeSeq" followed by sequence line.
# The header is parsed to extract the gene name (after ">"),
# and the sequence line provides the barcode key.
open (IN, '<', $bcs) or die ("Couldn't open file: $bcs\n");
while (my $line = <IN>) {
    chomp $line;
    @linesplit = split (/\t/,$line);
    my $name = @linesplit[0];
    my $bc = @linesplit[1];

    # Strip the ">" prefix from the FASTA header to get gene name
    my @tmp = split("\>", $name);
    $name = @tmp[1];
    my @data;

    push @data, $zero;     # Initialize count to 0
    push @data, $name;     # Store gene name
    @{$greenhash{$bc}} = @data;
    $counter++
}
close IN;

print "read in $counter BCs\n";

$counter == 0;

open (OUTFILE1, '>',$nooutfile) or die ("Couldn't open noooutfile");

# --- Stream through FASTQ and count barcode matches ---
# FASTQ format: 4 lines per read (header, sequence, +, quality).
# We extract the first $length bases from each sequence line and
# check for an exact match in the barcode hash.
open (IN, '<:gzip', $fastq) or die ("Couldn't open file: $fastq\n");
while (my $line = <IN>) {
    chomp $line;

    # Process sequence line (the line immediately after a header line)
    if ($linemark == 1) {
        my $test = substr($line, 0, $length);

        if (exists $greenhash{$test}) {
            # Exact match found — increment count for this barcode
            $matchedseq++;
            my @data = @{$greenhash{$test}};
            @data[0]++;
            @{$greenhash{$test}} = @data;

        } else {
            # No match — write to nomatch file
            $unmatched++;
            print OUTFILE1 "$line\n";
        }

    }

    # Track FASTQ record structure: header lines start with '@'
    if (index($line, '@') == 0) {
        $linemark++;
    } else {
        $linemark = $zero;
    }

}
close IN;
close OUTFILE1;

# --- Write barcode count results ---
open (OUTFILE2, '>',$outfile) or die ("Couldn't open outfile");

my @list = keys (%greenhash);
@list = sort {$a <=> $b} @list;
foreach(@list) {
    my $current = $_;
    my @data = @{$greenhash{$current}};
    # Output: gene_name <tab> barcode_sequence <tab> count
    print OUTFILE2 "@data[1]\t$current\t@data[0]\n"
}

close OUTFILE2;

print "$counter BCs found\n";
print "$matchedseq matched reads\n";
print "$unmatched no match found \n\n";
