# Ultrasound research landscape and gap analysis

Reviewed 11 December 2026. This is a targeted technical and methodological
scoping review, not a systematic review of diagnostic effectiveness. Searches
covered CRAN, DICOM/NEMA, PubMed, TCIA, AWS Open Data, Zenodo, Mendeley Data,
and the original software repositories. Search families included ultrasound
DICOM calibration and cine timing; compartment syndrome Doppler and pressure;
trauma/eFAST; muscle measurements; tracked freehand reconstruction; and open
ultrasound datasets with explicit licences. Primary sources determine inclusion;
dataset directories were used only to discover candidates.

## Available tools and the remaining integration problem

| Resource | What it provides | Implication for sonographR |
|---|---|---|
| [dicomr 0.1.0](https://CRAN.R-project.org/package=dicomr) | Native DICOM reading, multiframe pixels, region calibration and frame timing | Use as the import dependency; test our axis conversion and calibration independently. Its published codec limits remain applicable. |
| [oro.dicom 0.5.3](https://CRAN.R-project.org/package=oro.dicom) | Established R DICOM input/output | A useful general alternative; do not build another general DICOM parser. |
| [pydicom](https://pydicom.github.io/pydicom/stable/) | Python DICOM access and pixel decoding | Independent reference for real-data validation; optional development tool, not a runtime requirement. |
| [PLUS](https://pluslib.readthedocs.io/en/latest/algorithms/AlgorithmVolumeReconstruction.html) | Tracked acquisition and volume compounding | Complement its acquisition workflow with reproducible R analysis. Require calibrated image-to-reference transforms; report unobserved voxels. |
| [SlicerIGT](https://www.slicerigt.org/wp/user-tutorial/) | Interactive tracking and ultrasound workflows | Prefer established acquisition hardware integration; provide exportable geometry rather than another device driver. |
| [SlicerHeart](https://github.com/SlicerHeart/SlicerHeart/blob/master/Docs/ImageImportExport.md) | Vendor-aware ultrasound import, including Eigen Artemis | Support the explicitly documented Artemis voxel-size encoding and reject unsupported volume geometry. |
| [DeepACSA](https://github.com/PaulRitsche/DeepACSA) | Muscle cross-sectional-area segmentation | Accept externally produced masks; measurement and validation should not require a trained network. |
| [SMA](https://arxiv.org/abs/1905.09490) | ImageJ muscle architecture analysis | Provide calibrated landmarks and ROI measures; do not imply that generic thresholding estimates fascicles. |
| [UltraBones100k](https://github.com/luohwu/UltraBones100k) | Bone-surface labels, tracked sweeps and reconstruction examples | Relevant external benchmark for orthopaedic reconstruction; model training and hardware-specific adaptation are separate tasks. |
| [Open-H-RF](https://open-h.github.io/Open-H-RF/) | Permissively licensed raw channel data and beamforming ecosystem | RF reconstruction is a different layer from analysis of exported clinical images. Do not equate display intensities with quantitative backscatter. |

The useful contribution is a connected, auditable research workflow: collection
records -> calibrated image/ROI -> measurements -> repeated-measures analysis ->
figures and geometry with source receipts. Existing tools already cover decoding,
interactive annotation and specialised segmentation. The research need is to
connect these tasks while preserving units, acquisition settings, subject-level
denominators, uncertainty and provenance. This is a design conclusion from the
review, not a claim that no comparable software exists.

## Measurement and clinical boundaries

The [DICOM US Region Calibration module](https://dicom.nema.org/medical/dicom/current/output/chtml/part03/sect_C.8.5.5.html)
defines region bounds, physical units, reference pixels and signed deltas.
Spatial calibration can be in centimetres while a spectral region combines
seconds and centimetres/second. A single global pixel spacing cannot safely
describe a mixed B-mode/Doppler display. Selection must be explicit when several
regions qualify. Physical calipers and areas must stay inside their selected
region; centimetres must be converted to millimetres. Image indices and DICOM
zero-based region coordinates must be distinguished in tests.

The [Enhanced US Frame of Reference module](https://dicom.nema.org/medical/dicom/current/output/chtml/part03/sect_C.8.24.2.html)
defines spatial reference systems and mappings. Frame order is not a spatial
coordinate. A temporal cine must never silently become a volume. Reconstructions
need a documented volume encoding or a calibrated pose for every acquired plane.
Missing coverage must remain visible, rather than being presented as tissue.

The [AAOS 2025 acute compartment syndrome guideline](https://www.aaos.org/quality/quality-programs/acute-compartment-syndrome/)
addresses traumatised adult extremities; it is not a guideline for chronic
exertional disease. Its [full recommendations](https://www.aaos.org/globalassets/quality-and-practice-resources/acute-compartment-syndrome/2025-acs-rapid-update/acs-cpg-2025.pdf)
support clinical assessment and pressure monitoring in the appropriate setting.
The package therefore implements research measurements, not a rule-out test,
pressure estimate from a cuff setting, or treatment recommendation. A
[review of non-invasive methods](https://pmc.ncbi.nlm.nih.gov/articles/PMC9340208/)
describes several candidate measurements, including sonographic approaches;
their different mechanisms and evidence bases should remain separate.

The [eFAST diagnostic-accuracy review](https://pubmed.ncbi.nlm.nih.gov/31317856/)
reinforces the need to distinguish anatomical windows and target findings.
Research collection should record each window, laterality, image adequacy,
indeterminate results and reference assessment. A missing window is not a
negative scan. Lung, free-fluid, soft-tissue and vascular observations should
be recorded without inventing a universal trauma score.

For Doppler research, the fraction of an ROI containing displayed signal is a
signal-area fraction. It is not absolute blood flow or a calibrated velocity.
Gain, wall filter, pulse repetition frequency, probe pressure, motion and colour
map can change it. Monochrome microvascular modes require an independently
identified signal mask; a colour saturation heuristic cannot isolate them.
For contrast-enhanced images, a time-intensity curve measures recorded display
signal unless the acquisition/export supports a validated linearisation.
See the [WFUMB/EFSUMB liver CEUS recommendations](https://www.umbjournal.org/article/S0301-5629%2820%2930200-3/abstract)
for the specialised clinical context; liver tumour data are technical examples,
not evidence of performance in injured organs.

## Dataset selection and rights

| Dataset and source | Format / reuse | Intended role and limitations |
|---|---|---|
| [Prostate-MRI-US-Biopsy](https://www.cancerimagingarchive.net/collection/prostate-mri-us-biopsy/), DOI 10.7937/TCIA.2020.A61IOC1A | DICOM, CC BY 4.0 | Real vendor-encoded 3D ultrasound. The provider documents the private VoxelSize tag. Technical volume/geometry validation only; prostate biopsy is not trauma. |
| [B-mode-and-CEUS-Liver](https://www.cancerimagingarchive.net/collection/b-mode-and-ceus-liver/), DOI 10.7937/TCIA.2021.v4z7-tc39 | DICOM, CC BY 4.0 | Real cine, colour, calibration and timing. Scanner and contrast-phase differences require explicit handling. |
| [Clinical Ultrasound Image Repository](https://registry.opendata.aws/clinical-ultrasound-image-data/) | DICOM, CC BY-NC 4.0 | Abdominal/cardiac/obstetric interoperability samples. Academic reuse accepted for this project; do not bundle the images in an MIT source package. |
| [Transverse musculoskeletal ultrasound](https://data.mendeley.com/datasets/3jykz7wz8d/1), DOI 10.17632/3jykz7wz8d.1 | Image/mask dataset, CC BY 4.0 | Relevant muscle ROI and echogenicity research, including tibialis anterior. Exported images need external calibration for physical area. Cite the associated study, DOI 10.1016/j.compbiomed.2021.104623. |
| [UltraBones100k](https://huggingface.co/datasets/luohwu/UltraBones100k) | Images, poses and labels, CC BY 4.0 | Ex-vivo orthopaedic surface reconstruction. No inference about acute fracture diagnosis follows from software accuracy. |
| [Trackerless freehand validation data](https://zenodo.org/records/12752246) | HDF5, CC BY-NC-SA 4.0 with a challenge-specific usage statement | Forearm sweeps and calibration. The additional scope statement needs attention; record as a candidate, not an unrestricted redistribution source. |
| [Thyroid cine clips](https://aimi.stanford.edu/datasets/thyroid-ultrasound-cine-clip) | Cine images, access agreement | Do not assume directory listings establish redistribution rights. Not required for the initial validation set. |
| [Open-H-RF](https://github.com/open-h/Open-H-RF) | Raw channel data, CC BY 4.0 | Future quantitative-ultrasound interoperability; outside the initial exported-image API. |

Download bounded, deterministic samples instead of entire archives. Preserve
original bytes, source URL, collection/version, licence, retrieval date and
SHA-256. Derivatives need their own transformation record and attribution. Raw
data live outside Git. Only synthetic fixtures are shipped in the source tarball.
Permissive real-data figures may appear in the documentation with attribution
and a statement of cropping, resampling or display changes. Restricted data can
be validated locally without republishing their pixels.

## Statistical and validation needs

Repeated frames, ROIs, pressure stages and visits are nested within people.
Training/test splits must operate on subjects; repeated observations from one
person must not cross folds. Report acquisition counts and subject counts
separately. Aggregate technical replicates before paired stage comparisons.
Relative change from a zero baseline is undefined; report absolute change and
the reason a ratio is absent. A mean of individual ratios and a ratio of means
estimate different quantities and must not share a label.

The initial release will include deterministic grouped folds, paired summaries,
agreement, ROI overlap, explicitly directed ROC calculations and grouped
cross-validation for a small logistic baseline. These support analysis and
teaching, not a pretrained clinical detector. Empirical iteration should target
axis order, calibration, handling of missing metadata, true reconstruction
coverage and reproducibility on untouched validation cases.

## Release standard

Follow the [CRAN Repository Policy](https://cran.r-project.org/web/packages/policies.html):
clear copyright, portable code, bounded resources, no implicit downloads and
examples/vignettes that work offline. Test the built source package, not only
loaded development code. Publish exact check results, supported codecs and
known geometry limits. Cross-platform CI and an installed-package vignette run
are release evidence; local success alone does not establish CRAN acceptance.
