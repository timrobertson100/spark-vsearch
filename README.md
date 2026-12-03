# spark-vsearch

This is experimental, largely coded by Claude. Proceed with that understanding.

Runs [vsearch](https://github.com/torognes/vsearch) inside Spark executors. Spark handles only the
parallelism, retries and Iceberg I/O; vsearch does the work, one multi-threaded process per executor.

```
iceberg.test.occurrence_dna_derived_data (nucleotideSequenceID, sequence)
  → left-anti-join rows already annotated with this --udb-version   (incremental reruns)
  → repartition(--partitions)
  → per partition: stage UDB from HDFS (once per executor) → write FASTA → vsearch --usearch_global → parse
  → append to Iceberg table (Parquet), partitioned by udbVersion
```

## Build

```bash
VSEARCH_VERSION=<version you benchmarked> scripts/fetch-vsearch.sh   # bundles the Linux x86_64 (ubi7) binary
mvn package
```

`mvn package -Denforcer.skip` builds without the binary (for local dev / tests only).

## Run

Edit the placeholders in `scripts/submit-k8s.sh`, then:

```bash
scripts/submit-k8s.sh --limit 50000 --partitions 2    # trial run
scripts/submit-k8s.sh                                 # full run
```

Key settings: `spark.executor.cores = --threads` (e.g. 16). The vsearch stage asks for `--threads` CPUs per task
(stage-level scheduling), so it runs one vsearch process per executor using all its cores; every other stage
uses `spark.task.cpus=1` and runs one task per core. vsearch's ~30GB is native memory, so it goes in `spark.executor.memoryOverhead` (40g), not the JVM heap.

## Output table

| column | notes |
|---|---|
| dnaSequenceID | from the source table |
| hitRank | 1..maxhits in vsearch's reported order; null when no hit |
| target | reference label from the UDB; null when no hit |
| identity, alnLen, mismatches, gapOpens, qcov, tcov, qilo, qihi, tilo, tihi | vsearch userfields `id, alnlen, mism, opens, qcov, tcov, qilo, qihi, tilo, tihi` |
| udbVersion, vsearchVersion, runTs | provenance |

Every submitted sequence appears at least once (`--output_no_hits`); each task checks this and fails if
not, so a partial vsearch run cannot be committed.

## Arguments

| arg | default |
|---|---|
| `--target-table` | required |
| `--udb` | required, HDFS path to the `.udb` |
| `--udb-version` | UDB file name. Put a date/version in it: reruns skip sequences already done for this value |
| `--source-table` | `iceberg.test.occurrence_dna_derived_data` |
| `--partitions` | 16 |
| `--threads` | 24 |
| `--vsearch-args` | `--id 1.0 --query_cov 0.75 --n_mismatch --maxaccepts 100 --maxrejects 100 --maxhits 10` |
| `--local-dir` | first entry of `SPARK_LOCAL_DIRS` on the executor |
| `--limit` | none |
