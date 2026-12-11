# sonographR implementation concept

Version 0.1.0 design, 11 December 2026. Companion: [research review](RESEARCH.md).

## Purpose and users

An R research package for collecting, measuring, analysing and visualising
ultrasound in trauma and orthopaedic research. Intended users are clinicians,
researchers and analysts working with exported images, annotated ROIs and
repeated acquisition records. It belongs in the CTTIR DICOM Imaging group.

The motivating compartment-perfusion workflow was informed by the methods in
Philipp Hube's private study. Public examples use independently constructed
synthetic observations. No private participant records, manuscript figures or
unpublished diagnostic estimates are included. Keep pressure-stage experiments
distinct from clinical reference diagnoses and preserve the distinction between
external cuff pressure and measured intracompartmental pressure.

## Workflow and data contracts

1. **Collect:** create a typed acquisition registry containing subject, visit,
   acquisition, anatomy, laterality, mode, operator and acquisition settings.
   Validate identifiers and repeated-acquisition keys; record QC decisions and
   indeterminate observations. Export a data dictionary and CSV for data entry.
2. **Import:** `dicomr` decodes DICOM. Convert once to arrays ordered row, column,
   frame, channel. Preserve the source hash, frame numbers, source timing and
   technical metadata. Do not expose identifying header values in print methods.
3. **Calibrate:** select a DICOM spatial region explicitly when ambiguous, or
   provide a documented manual calibration. Distances use x=column, y=row,
   one-based pixel centres; DICOM bounds are converted at import. Reject
   measurements outside the calibrated region. Preserve temporal versus spatial
   frame semantics.
4. **Annotate and measure:** rectangle/polygon masks, calibrated lengths/angles
   and areas, descriptive grayscale statistics, Dice/Jaccard, colour-signal
   masks and signal-area fractions. Record thresholds and masks for review.
   Imported expert masks remain the preferred reference.
5. **Analyse:** Doppler waveform indices from measured velocities; ROI
   time-intensity curves and descriptive enhancement summaries; paired
   baseline changes; Bland-Altman summaries; grouped folds and logistic
   cross-validation with no participant overlap. Zero denominators and missing
   timing/calibration receive explicit errors or documented missing results.
6. **Reconstruct:** accept parallel slices with verified spacing or calibrated
   4-by-4 image-to-world transforms. Compound samples onto an explicit Cartesian
   grid, retain observation weights and missing coverage. Read the documented
   Eigen Artemis volume encoding separately. No inference of 3D from cine time.
7. **Visualise and export:** physical-coordinate slices, cine-derived M-mode,
   ROI overlays, trajectories and curves; orthogonal volume views, surface
   meshes and optional interactive 3D. Export volumes to NRRD and surfaces to
   PLY for inspection in other tools. Label synthetic and real technical
   examples visibly.
8. **Reproduce:** dataset catalogue, opt-in downloads with SHA-256 verification,
   licence and citation records, immutable raw files, reproducible figure and
   validation scripts. Examples and CRAN tests are network-independent.

## Trauma applications

| Use case | Deliverable in the first release | What requires separate validation |
|---|---|---|
| Compartment/muscle perfusion | ROI signal fractions, repeat aggregation, paired change, grouped analysis | Clinical diagnosis; proprietary monochrome signal extraction |
| Muscle, tendon and haematoma | Calibrated ROI area, calipers, echogenicity descriptors, longitudinal records | Automatic anatomical segmentation and scanner-independent tissue properties |
| Peripheral vascular studies | Spectral coordinate conversion, measured-velocity RI/PI, colour ROI QC | Absolute flow from screenshots and validated stenosis criteria |
| eFAST and lung research | Window/quality registry, cine/M-mode inspection, finding records | Automated free-fluid, pneumothorax or injury classification |
| CEUS research | Timed ROI signal and enhancement summaries | Quantitative perfusion without validated acquisition linearisation |
| 3D orthopaedic research | Pose-aware reconstruction, coverage maps, meshes and external export | Trackerless pose inference and surgical navigation |

## Engineering decisions

Base R for numerical and plotting functions; small S3 objects; `dicomr` for
DICOM; `digest` for SHA-256; optional `rgl` for interactive meshes. Keep the
package independent of Python, a GPU, network services and device drivers.
Avoid automatic de-identification claims: a header-risk audit cannot certify
removal of burned-in labels or private identifying content.

Memory limits are checked before pixel decoding and volume allocation. Reject
non-finite, non-integer or inconsistent dimensions; validate rigid poses and
positive voxel spacing. Reconstruction is bounded and deterministic. Unknown
geometry is an actionable error. Return raw measurements and denominators,
not only rounded plot labels.

## Milestones and acceptance

| Milestone | Acceptance evidence |
|---|---|
| M1 Research and design | Source review, licence matrix, architecture record; repository on main |
| M2 Core collection and measurements | Synthetic DICOM and analytic geometry tests; documented public API |
| M3 Real-data refinement and reconstruction | Bounded DICOM samples from multiple collections; independent pydicom checks; known-geometry reconstruction tests; downloadable receipts |
| M4 Documentation and qualification | README showcase; getting-started, compartment, DICOM, deep-dive and reconstruction vignettes; source build/check; test coverage; installed examples; CI |
| M5 Suite integration | CTTIR website DICOM Imaging entry, R-universe registration, published documentation and verified remote main |

Milestones are pushed to main with the configured repository identity. The
release report must distinguish verified checks, unavailable platform checks,
data coverage and clinical limitations. CRAN readiness is a submission target;
CRAN submission and acceptance are separate events.
