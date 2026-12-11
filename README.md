# sonographR <img src="man/figures/logo-with-name.png" align="right" width="155" alt="sonographR hex logo" />

**Calibrated ultrasound research, from acquisition records to 3D reconstruction.**

[![R-CMD-check](https://github.com/CTTIR/sonographR/actions/workflows/R-CMD-check.yaml/badge.svg)](https://github.com/CTTIR/sonographR/actions/workflows/R-CMD-check.yaml)
[![Documentation](https://github.com/CTTIR/sonographR/actions/workflows/pkgdown.yaml/badge.svg)](https://cttir.github.io/sonographR/)
[![R-universe](https://cttir.r-universe.dev/badges/sonographR)](https://cttir.r-universe.dev/sonographR)
[![Licence: MIT](https://img.shields.io/badge/code-MIT-blue.svg)](LICENSE.md)

sonographR connects DICOM ultrasound, acquisition context, reviewed regions of
interest, repeated measurements and reproducible figures. It is part of the
**CTTIR DICOM Imaging** group, with workflows for trauma and orthopaedic imaging
research: compartment perfusion, muscle and soft tissue, vascular measurements,
eFAST collection and spatial ultrasound reconstruction.

[Getting started](https://cttir.github.io/sonographR/articles/getting-started.html) ·
[Function reference](https://cttir.github.io/sonographR/reference/index.html) ·
[Research review](https://github.com/CTTIR/sonographR/blob/main/design/RESEARCH.md) · [Detailed concept](https://github.com/CTTIR/sonographR/blob/main/design/CONCEPT.md)

## Install

```r
# Development release
install.packages("pak")
pak::pak("CTTIR/sonographR")

# CTTIR binary/source repository, once its build is available
install.packages("sonographR", repos = c(
  "https://cttir.r-universe.dev", "https://cloud.r-project.org"
))
```

Requires R >= 4.1. DICOM decoding uses `dicomr`; source installation of that
dependency needs its documented libjpeg and zlib development libraries.
Python and a GPU are not required. Interactive 3D optionally uses `rgl`.
Version 0.1.0 is a development release prepared for CRAN review; it has not been
submitted to or accepted by CRAN.

## A complete first measurement

```r
library(sonographR)

# Deterministic teaching data; no patient images or downloads
example <- sono_example("doppler")
plot_sono(example$image, roi = example$roi)
roi_metrics(example$image, example$roi)

signal <- colour_signal(example$image, example$roi,
                        saturation = 0.3, value = 0.15)
signal_fraction(signal, example$roi)

# Import a real acquisition with explicit selection when regions are ambiguous
# image <- read_ultrasound("acquisition.dcm", region = 1)
# ultrasound_regions("acquisition.dcm")
```

![Synthetic Doppler ROI and timed cine workflow](man/figures/workflow.png)

The denominator is the valid ROI pixel count. Displayed colour area is not
absolute blood flow. Physical measurements use the selected region's
calibration; unknown calibration remains unknown. Timing comes from acquisition
metadata, with display-rate substitution requiring an explicit choice.

## Choose a workflow

| Research task | Functions and tutorial |
|---|---|
| Collection, settings and adequacy | `acquisition_template()`, `validate_acquisitions()`, `efast_completeness()` — [Trauma collection](https://cttir.github.io/sonographR/articles/trauma-collection.html) |
| DICOM regions, units and privacy inspection | `read_ultrasound()`, `ultrasound_regions()`, `dicom_privacy_audit()` — [DICOM deep dive](https://cttir.github.io/sonographR/articles/dicom-calibration.html) |
| Calipers, area and external segmentations | `measure_distance()`, `measure_angle()`, `roi_metrics()`, `segmentation_overlap()` |
| Compartment perfusion research | `colour_signal()`, `signal_fraction()`, `aggregate_repeats()`, `paired_change()` — [Worked study](https://cttir.github.io/sonographR/articles/compartment-perfusion.html) |
| Cine, spectral measurements and study validation | `time_intensity()`, `cine_mmode()`, `doppler_indices()`, `grouped_logistic_cv()` — [Analysis deep dive](https://cttir.github.io/sonographR/articles/deep-dive.html) |
| Spatial reconstruction and export | `reconstruct_volume()`, `surface_mesh()`, `view_surface()`, `write_sono_nrrd()` — [3D tutorial](https://cttir.github.io/sonographR/articles/reconstruction.html) |

## Preserve the participant as the analysis unit

The motivating compartment-perfusion workflow separates acquisition phase,
Doppler mode, technical repeats and participant identity. The public tutorial
uses independently constructed synthetic observations; it contains no private
study records or unpublished results.

```r
observations <- sono_example("study")
participant_means <- aggregate_repeats(observations)
# Grouped validation keeps every record from one participant in one fold.
```

![Paired synthetic study after aggregating technical repeats](man/figures/paired-study.png)

Lines connect paired participant means; orange points show their group mean.
Frame count is not participant count. Choose the estimand before aggregating;
an average of individual relative changes is different from a ratio of means.
Zero baselines produce undefined relative changes, not invented percentages.

## Reconstruct with known spatial geometry

```r
sweep <- sono_example("sweep")
volume <- reconstruct_volume(sweep$image, sweep$poses,
                             spacing_mm = c(1, 1, 1))
stopifnot(max(abs(volume$values - sweep$truth$values)) < 1e-12)
mesh <- surface_mesh(volume, level = 0.65)
plot_surface(mesh)
# view_surface(mesh)                  # Rotate and zoom with optional rgl
# write_sono_nrrd(volume, "sweep.nrrd")
# write_sono_ply(mesh, "surface.ply")
```

![Synthetic spatial sweep and reconstructed three-dimensional voxel boundary](man/figures/reconstruction.png)

Each plane needs a calibrated image-to-world pose. A temporal cine alone does
not supply 3D geometry. Unobserved voxels stay `NA`, coverage weights are
retained, and the surface exposes sampled voxel boundaries. An intensity
threshold is a display example, not an anatomical segmentation.

## Exercised on openly available DICOM data

The implementation was iteratively checked on **18 DICOM objects from seven
subjects in three collections**: 808 frames/slices and 359,697,212 decoded
channel samples. All samples, selected spacing and timing matched an independent
pydicom comparison. This is bounded technical interoperability evidence, not
clinical validation or universal vendor support.

![Orthogonal sections of a real TCIA ultrasound volume](man/figures/real-volume.png)

**Source:** Natarajan S, Priester A, Margolis D, Huang J, Marks L (2020),
*Prostate MRI and Ultrasound With Pathology and Coordinates of Tracked Biopsy*,
version 2, TCIA. [Dataset DOI](https://doi.org/10.7937/TCIA.2020.A61IOC1A),
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
Subject 0001; nearest-sample display reduction by three; orthogonal midplanes;
standard PixelSpacing selected. Coordinates are local, not patient axes.
Prostate imaging tests geometry and does not establish trauma performance.

![Cropped B-mode frame from TCIA LiverUS-107](man/figures/real-liver.png)

**Source:** Eisenbrey J, Lyshchik A, Wessner C (2021), *Ultrasound data of a
variety of liver masses*, TCIA. [Dataset DOI](https://doi.org/10.7937/TCIA.2021.v4z7-tc39),
[CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
LiverUS-107, first object/frame; cropped to calibrated region 1 with display
colour conversion. Clinical Ultrasound Image Repository samples were also
checked under CC BY-NC 4.0; their pixels are not republished here.

```r
ultrasound_datasets()   # Sources, rights and limitations
ultrasound_downloads()  # Bounded samples with pinned SHA-256 checksums
# Explicit opt-in; installation and checks never download datasets:
# download_ultrasound("prostate-0001", destdir = "research-data")
# For a listed noncommercial sample, also set academic_use = TRUE.
```

[Open-data walkthrough](https://cttir.github.io/sonographR/articles/open-data-validation.html) ·
[Reproduction scripts and results](https://github.com/CTTIR/sonographR/blob/main/validation/README.md)

## Scope and quality

The [research review](https://github.com/CTTIR/sonographR/blob/main/design/RESEARCH.md) explains how sonographR complements
DICOM readers, PLUS, 3D Slicer and specialist segmentation software. The
[concept](https://github.com/CTTIR/sonographR/blob/main/design/CONCEPT.md) specifies units, array conventions, inference
boundaries and staged acceptance criteria.

All six installed vignettes and examples run offline on synthetic data. Tests
cover asymmetric pixel orientation, anisotropic calibration, repeated-subject
splits, known-truth reconstruction, missing coverage and protected exports.
CI checks Linux, Windows and macOS. Real-data validation is a separate,
reproducible opt-in workflow; [release evidence](https://github.com/CTTIR/sonographR/blob/main/validation/README.md) records
what was actually tested.

Research software: no diagnostic classifier, compartment-pressure estimate or
treatment recommendation is supplied. Exported display intensity is not raw
acoustic intensity. Supported DICOM codecs are bounded by `dicomr`; unsupported
vendor volumes require a documented adapter. Privacy inspection cannot certify
de-identification, including burned-in text.

Code and synthetic examples are MIT licensed. External datasets and their
figures retain their stated licences. Use `citation("sonographR")` and cite the
original dataset when reusing an example. Report reproducible problems through
[GitHub issues](https://github.com/CTTIR/sonographR/issues), using synthetic or
appropriately de-identified material.
