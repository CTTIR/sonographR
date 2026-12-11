# sonographR 0.1.0

* Introduces typed acquisition registries and explicit eFAST window completeness.
* Adds ultrasound DICOM import with region-specific calibration and source timing.
* Provides ROI geometry, Doppler signal fractions, spectral coordinates,
  velocity indices, time-intensity curves and cine-derived M-mode.
* Adds repeated-acquisition summaries, paired change, agreement, directed ROC
  analysis and subject-grouped logistic validation.
* Reconstructs calibrated planes with observation weights and explicit holes;
  supports the documented Eigen Artemis volume encoding with auditable spacing
  choices, voxel surfaces, NRRD/PLY export and optional interactive viewing.
* Includes independent synthetic examples and checksum-pinned external data
  manifests with original licence and citation information.
* Verifies dynamically rebuilt download archives against pinned member names,
  sizes and SHA-256 values, while recording each delivered container hash.
