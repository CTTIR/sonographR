# Validation and release evidence

The scripts separate analytical correctness, DICOM interoperability and clinical
claims. No patient-level clinical performance was estimated. Public results
contain source collection identifiers, hashes and technical summaries only.

## Offline checks

```sh
Rscript -e 'roxygen2::roxygenise(); testthat::test_local()'
R CMD build .
R CMD check --as-cran sonographR_0.1.0.tar.gz
Rscript -e 'covr::package_coverage()'
```

Tests exercise asymmetric DICOM pixels; anisotropic, bounded calibration;
acquisition versus display timing; signed spectral coordinates; crop offsets;
valid ROI denominators; paired estimands and subject isolation; known spatial
reconstruction and weight conservation; missing coverage; surface geometry;
privacy-audit output; and protected exports. Six installed vignettes execute
without internet, external data, OpenGL or Python.

## Reproduce the external validation

Create a separate data directory. Inspect `ultrasound_downloads()` and call
`download_ultrasound()` for each selected sample. Extract prostate archives into
`RAW_ROOT/prostate/Prostate-MRI-US-Biopsy-0001/` (and 0002, 0003), the liver archive
into `RAW_ROOT/liver/LiverUS-107/`, and put the 12 individual Clinical Ultrasound
Image Repository DICOMs in `RAW_ROOT/monai/`. Use `academic_use=TRUE` for eligible
noncommercial samples. Preserve the original archives and download receipts.

```sh
R CMD INSTALL .
Rscript validation/validate_dicom.R RAW_ROOT OUTPUT_DIRECTORY
python validation/compare_pydicom.py RAW_ROOT OUTPUT_DIRECTORY
```

Python reference requirements: pydicom, numpy and Pillow. No external files are
downloaded by either validation script. The Python comparator reads the R result
CSV in the output directory. `data-raw/make_figures.R RAW_ROOT` recreates the
README figures after installing the package. Public real-data figures are
attributed CC BY derivatives; noncommercial samples are not displayed.

## Recorded results

[Independent summary](results/independent-summary.json): 18 objects, seven
subjects, 808 frames/slices, 359,697,212 channel samples. All decoded samples,
selected spacing and available timing match pydicom. Per-file evidence:
[R results](results/dicom-r-results.csv),
[reference comparison](results/independent-reference.csv), and
[download receipts](results/download-receipts.json).

The prostate-0003 standard/private spacing disagreement is retained in the
results. An explicit standard-PixelSpacing choice was used; no anatomical
accuracy conclusion follows from that choice. Unsupported formats and vendors
are not implied to pass. Samples were deliberately chosen for decoding and
geometry diversity rather than clinical representativeness.

Current platform checks are visible in
[GitHub Actions](https://github.com/CTTIR/sonographR/actions/workflows/R-CMD-check.yaml).
The release record below is updated after the final source and documentation
checks. CRAN readiness is not CRAN acceptance; no submission is automated.
