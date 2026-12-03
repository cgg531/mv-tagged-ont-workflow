# mv-tagged-ont-workflow

Generate benchmark-grade, move-table-tagged ONT reads from public POD5 signal, for use with signal-aware variant callers such as [Clair3 v2](https://doi.org/10.1093/bioinformatics/btag376).

## Why this exists

Signal-aware long-read variant calling consumes the ONT move-table (`mv`) tag, which records how many raw-signal samples were assigned to each base. The tag is only written when the basecaller is asked for it.

Two assumptions are easy to make, and both turn out to be false:

1. **That the public GIAB releases used to benchmark such tools carry `mv`.** They do not. Across 2,000 reads sampled from each of the two GIAB 2025.01 HG002 products (haplotagged CRAM and basecall BAM), the tag is absent.
2. **That some other public human dataset does, at usable quality.** The only public HG002 dataset we could find that carries `mv` is the [minimod release on Dryad](https://doi.org/10.5061/dryad.c59zw3rm7). It has a mean base quality of **Q11.3**, and in a 5,000-read sample only **1.4%** of primary alignments reach 5% divergence from GRCh38, with **41.9%** of reads failing to align at all. That is roughly 30 Phred units below benchmark quality.

So the tagged data have to be made. These scripts do that, using only public inputs.

## What it produces

From 147.9 GB of GIAB 2025.01 POD5 (17 files, HG002 flow cell `PAW70337`, ~4.4x genome coverage):

| Property | Value |
|---|---|
| Basecalled BAM | 11 GB |
| **Mean base quality** | **Q42.0** |
| Mean read length | 17,590 bp |
| chr20 reads | 13,782 |
| Mean depth (chr20) | 3.56x (92.0% covered) |
| MAPQ >= 20 | **91.9%** |
| **`mv` retained after alignment** | **100% (5,000/5,000)** |

Compare with Q11.3 for the only public alternative.

## Requirements

- Linux with CUDA-capable GPU (tested on an RTX 5090 / 32 GB; a single 2 GB POD5 file also completes on an 8 GB laptop GPU)
- [Dorado](https://github.com/nanoporetech/dorado) >= 2.1
- samtools, minimap2
- ~500 GB disk for 10x coverage; ~200 GB for 5x

## Quick start

```bash
# 1. download a subset of POD5 files (see scripts/01)
bash scripts/01_download_pod5.sh pod5_list.txt ./pod5 4

# 2. basecall with move tables
bash scripts/02_basecall.sh ./pod5 ./models ./bam

# 3. align while preserving tags, keep chr20
bash scripts/03_align_keep_tags.sh ./bam ref.fa ./out

# 4. verify tag retention and mapping quality
bash scripts/04_verify.sh ./out/chr20.mv.bam chr20
```

## The two pitfalls that cost us the most time

### 1. `minimap2` silently drops `mv` on BAM input

Aligning the unaligned BAM directly produces alignments with no `mv` field: **0 of 100 records**. Converting to FASTQ with `samtools fastq -T mv` and aligning with `minimap2 -y` retains it on **all 100**.

The reason: `-y` copies the FASTQ comment field, and a BAM stores its auxiliary tags in a binary field that `-y` does not propagate. There is no warning; the tag is simply gone.

### 2. Aligning against a single-chromosome reference produces wrong-but-valid alignments

If you only care about one chromosome it is tempting to align against that chromosome alone. Reads from elsewhere in the genome are then forced onto it. In our test this dropped the fraction of chr20 alignments with MAPQ >= 20 from **91.9% to 7.4%** and raised the mean divergence to 8.8% — both artefacts of the missing decoy sequences, not properties of the data.

Always align against the full reference, then filter.

## Notes on scale

Coverage is set by how much POD5 you download. Files are independent, so any subset gives an approximately random read sample.

| Target coverage | POD5 | Basecall time (RTX 5090) |
|---|---|---|
| 4.4x | ~148 GB | ~2 h |
| 10x | ~334 GB | ~5 h |
| 20x | ~670 GB | ~10 h |

Basecalling throughput measured here: **527 s per GB of POD5** on a single 8 GB laptop GPU, roughly 5x faster on the RTX 5090.

## What we could not establish

The workflow produces usable data; it does not by itself answer whether the signal channel helps. A demonstration run at 3.56x with and without `--enable_dwell_time` showed the dwell arm calling far fewer variants (7,633 vs 18,761), with false positives falling from 6,780 to 751 and recall falling from 42.95% to 32.87%. At that depth the effect of the signal channel cannot be separated from model calibration, and we draw no conclusion from it. Coverage of 20x or more would be needed.

## Citation

If this helps, please cite the technical note:

> Cui G. Obtaining move-table-tagged ONT data for signal-aware variant calling: a data-availability survey and a reproducible workflow. bioRxiv (2026).

## License

MIT
