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
noncommercial samples. Preserve the original archives and download receipts. TCIA ZIP timestamps
change between requests: the downloader verifies every member against
`inst/extdata/download-members.csv` when the container hash differs. Changed
DICOM bytes, licence files, names or sizes are rejected; the receipt records the
actual container hash.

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

## Version 0.1.0 qualification, 11 December 2026

- Source package built successfully, approximately 206 KiB, containing six
  rendered vignettes and only a synthetic DICOM fixture.
- Full local `R CMD check --as-cran` on Ubuntu 26.04 / R 4.6.1: **0 errors,
  0 warnings, 1 NOTE (new submission)**. PDF and HTML manuals, examples, tests,
  rebuilt vignettes and incoming URLs passed.
- **184 expectations**, no failed tests, warnings or skipped tests.
- **88.20% local test-only line coverage**; the hosted suite measured **86.37%**
  and passed its absolute 85% floor. Both measurements are environment-specific. Per-line details are in `results/coverage-by-line.csv`.
- Linux release/devel/oldrel-1/oldrel-3, Windows release and macOS release all
  passed for source commit `0c199a0ac187079040df6c8f2bd8f67fdd512504`:
  [six-platform check](https://github.com/CTTIR/sonographR/actions/runs/48743378681).
- The [documentation deployment](https://github.com/CTTIR/sonographR/actions/runs/48743378374)
  passed. Rendered local links, anchors and assets passed inspection; the live
  tutorial, real-data figures and interactive widget assets returned HTTP 200.
  Static figures were visually reviewed. The browser host was unavailable for
  a live interactive rotation test; widget construction and serialization ran
  during both local and hosted documentation builds.
- All 16 original download files passed the package download API's cached
  checksum verification; raw originals are preserved separately from Git.
  Fresh requests for all four TCIA archives and one noncommercial DICOM sample
  also passed. [Fresh download receipts](results/fresh-downloads.csv) record
  four archive-member verifications and one direct-file verification. Regression
  tests reject altered contents even when member names and sizes are unchanged.
- CTTIR's website deployment passed with the DICOM Imaging entry. R-universe
  registration and sonographR's upstream identity check passed. The broader
  registry's upstream job reports failures in four pre-existing entries, and
  the hosted universe refresh also fails on those inaccessible sources.
  R-universe availability is therefore still blocked externally; the documented
  GitHub installation route is available.

See `results/release.json` for the source artifact hash and check references.
CRAN has not reviewed or accepted this release, and none of these checks
establish clinical diagnostic accuracy.
