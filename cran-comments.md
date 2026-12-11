## Test environments

* Local Ubuntu 26.04, R 4.6.1: R CMD check --as-cran, including PDF manual.
* GitHub Actions: Windows release, macOS release, Ubuntu release, devel,
  oldrel-1 and oldrel-3.

## R CMD check results

0 errors | 0 warnings | 1 note

* This is a new submission.

The local incoming URL checks pass. All six installed vignettes build offline.
Examples, tests and vignettes use independently constructed synthetic data;
no external datasets are downloaded during installation or checks. Optional
interactive 3D is shown in a website-only article and requires rgl.

## Additional validation

184 test expectations pass. Local test-only line coverage is 88.20%; hosted coverage is 86.37%, passing
the 85% CI floor. A separate opt-in validation compared all pixels, selected spacing
and available timing of 18 public DICOM objects against pydicom. External
source files retain their original licences and are not in the source tarball.
Only an independently constructed synthetic DICOM fixture is bundled.

The package provides research measurements, not clinical diagnostic claims.
No reverse dependencies exist for this initial submission. This file prepares
a submission; no CRAN submission has been performed.
