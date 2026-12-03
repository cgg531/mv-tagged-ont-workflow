# Pitfalls

Four things that cost us time. None of them produce an error; all of them produce wrong or silently degraded results.

## 1. `minimap2` drops `mv` when the input is a BAM

**Symptom:** alignments exist, look normal, and have no `mv` field.

**Measured:** 0 of 100 records retained the tag when the unaligned BAM was passed directly to `minimap2`. Via `samtools fastq -T mv` + `minimap2 -y`: 100 of 100.

**Cause:** `-y` copies the FASTA/Q comment field into the SAM output. A BAM keeps auxiliary tags in a binary block that `-y` does not propagate.

**Fix:** always round-trip through FASTQ with an explicit tag list.

```bash
samtools fastq -T mv in.bam | minimap2 -ax map-ont -y ref.fa - | samtools sort -o out.bam
```

Note that `-T '*'` copies every tag, which for `mv` plus `MM`/`ML` can inflate the FASTQ several-fold. Listing only what you need keeps I/O manageable.

## 2. A single-chromosome reference corrupts mapping quality

**Symptom:** low MAPQ almost everywhere, high divergence, a plausible-looking but wrong BAM.

**Measured:** aligning against chr20 alone gave MAPQ >= 20 for **7.4%** of alignments. Aligning the same reads against full GRCh38 gave **91.9%**.

**Cause:** with no decoys, reads from other chromosomes are forced onto the target. They align badly but validly, and they compete with true reads for the same loci.

**Fix:** align to the complete reference, then filter by chromosome.

## 3. CRLF in a file manifest

**Symptom:** every download request returns HTTP 404 (or `wget` exit code 8) even though the URLs work when pasted manually.

**Cause:** a manifest written on Windows ends each line with `\r\n`, so each constructed URL ends with a carriage return.

**Fix:** strip it on read.

```bash
tr -d '\r' < manifest.txt | xargs ...
```

## 4. Background jobs killed when the SSH session closes

**Symptom:** a download or basecall starts, appears to progress, and is gone minutes later. `nohup` and `setsid` do not help.

**Cause:** some managed GPU platforms (AutoDL among them) terminate the whole process group on disconnect.

**Fix:** use `screen` or `tmux`.

```bash
screen -dmS bc bash 02_basecall.sh pod5 models bam
```

Related trap: `pkill -f <script>` will kill your own shell if the script name appears in the invoking command line. Kill the specific child process type instead (`pkill -x wget`).

## 5. A note on which basecalling model to use

The only public `mv`-tagged HG002 dataset was basecalled with a modification-oriented HAC model (`dna_r10.4.1_e8.2_400bps_5khz_modbases_5hmc_5mc_cg_hac@v4.3.0`) and has a mean base quality of Q11.3. That is fine for base-modification work and far too low for GIAB benchmarking.

If you need modified-base calls *and* benchmark-grade accuracy, use a current SUP model with `--modified-bases` rather than an older combined model, and check the resulting mean quality before building a benchmark on top of it.
