# Symbiodiniaceae dark diversity across coral hosts, a meta-analysis of public ITS2 amplicon data

This repository contains the code used to reprocess public Symbiodiniaceae ITS2 amplicon datasets 
from reef-building corals with one common pipeline, so that symbiont communities can be compared across hosts and regions.

## Repository structure

```
├── README.md
├── environment/          conda environment files (its2_prep, dada2)
├── 01_preprocessing/     SLURM scripts: input checks, cutadapt, status report, summary table
│   └──studies_by_primerset.tsv    study table: primers, file suffixes, paths
├── 02_dada2/             R scripts for DADA2 
├── 03_analysis/          downstream analysis in R
└── docs/                 notes, decisions per study
```

## Data 

Raw reads are public and are not stored here because of their size. Every study is listed in `studies_by_primerset.tsv`.
[The full supplementary table with the full accession list, host species and metadata can be found here: link]

## Decisions and exclusions

- Primers were removed per study with cutadapt; merging was left to DADA2.
- Samples with fewer than x read pairs after primer removal were excluded.

## Acknowledgements

Computing was done on the CETA high-performance cluster at CCMAR, Portugal.

## Contact

Sophie Dobianer, sophie.dobianer@gmail.com
