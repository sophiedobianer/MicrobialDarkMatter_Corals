# ITS2 primer removal for amplicon studies done on CCMAR HPC cluster (SLURM + cutadapt)

Removes  primers from the paired-end Symbiodiniaceae ITS2 reads of many public studies, 
one output folder per study and per species, ready for DADA2. 
**No read merging is done here**; DADA2 merges the pairs later.

## Requirements
- SLURM cluster, conda/miniforge
- cutadapt: `conda env create -f environment.yml` (env name `its2_prep`)

## Layout
```
raw_data/<study>/<sample>_1.fastq.gz, <sample>_2.fastq.gz      (input, one folder per study)
preprocessed/<study>/...                                        (output, same file names, always .gz)
preprocessed/<study>/logs/summary.tsv                           (read pairs in / kept per sample)
```
`data/studies_by_primerset.tsv` lists every study with its primer pair and file suffixes
(columns: primer_set, study, fastq_dir, fwd_primer, rev_primer, r1_suffix, r2_suffix).
`fastq_dir` is relative here: run the scripts from the folder that contains `raw_data/`, or edit the paths.

## Workflow
Run from the project folder (scripts write to `slurm_logs/`).

1. **Check inputs** (missing mates, corrupted gzip): `sbatch --wrap="scripts/check_inputs.sh data/studies_by_primerset.tsv"`
2. **Primer removal**, one array job per primer set, one task per study:
   `scripts/submit_by_primerset.sh data/studies_by_primerset.tsv set1 set2 set4`
   Single study: `sbatch --array=N --export=ALL,TSV=data/studies_by_primerset.tsv,SET=set1 scripts/preprocess_study.sbatch`
   Finished samples are skipped, so a job can safely be resubmitted.
3. **Status**: `scripts/status_report.sh data/studies_by_primerset.tsv` (DONE, DONE_LOW_RETENTION, FAILED_SAMPLES, NOT_STARTED).
4. **Broken downloads**: `scripts/redownload_ena.sh <study_dir> --bad`
5. **Summary table**: `sbatch --wrap="scripts/make_summary_all.sh"` gives `preprocessed_summary_all.tsv`
   (study, sample, pairs_in, pairs_kept, pct_kept).
6. **Keep-lists for DADA2**: `scripts/make_keep_lists.sh x` writes one list of samples per study with at least x read pairs.

## cutadapt settings (preprocess_study.sbatch)
- Linked adapters: `-g "FWD;required...REVRC;optional"` and `-G "REV;required...FWDRC;optional"`
  (primer at the 5' end is required, the reverse complement of the opposite primer at the 3' end is removed if present)
- `-e 0.1 -O 10 --match-read-wildcards --discard-untrimmed -m 50`

## Special cases
- `preprocess_ends_only.sbatch`: for studies whose reads do not start with a primer but end with the reverse complement
  of the opposite primer. Only the 3' ends are trimmed, and the output files are swapped (`_1` = forward strand) so that
  DADA2 sees forward/reverse in the usual order.
- Studies deposited already primer-trimmed were not processed (files linked instead).
- Studies without usable ITS2 in the deposit were excluded.

## Primer sets
| set | forward | reverse |
|---|---|---|
| set1 | GTGAATTGCAGAACTCCGTG | CCTCCGCTTACTTATATGCTT |
| set2 | GAATTGCAGAACTCCGTG | GGGATCCATATGCTTAAGTTCAGCGGGT |
| set4 | GAATTGCAGAACTCCGTGAACC | CGGGTTCWCTTGTYTGACTTCATGC |
