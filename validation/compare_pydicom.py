"""Independent byte-level reference, geometry and timing check.

python validation/compare_pydicom.py RAW_ROOT OUTPUT_DIRECTORY
Requires numpy and pydicom. Does not publish pixels or identifier values.
"""
import csv
import hashlib
import json
import pathlib
import sys

import numpy as np
import pydicom

raw_root, output = map(pathlib.Path, sys.argv[1:])
rows = list(csv.DictReader((output / "dicom-r-results.csv").open()))
results = []
for row in rows:
    ds = pydicom.dcmread(raw_root / row["file"])
    assert ds.BitsStored == 8
    arr = ds.pixel_array
    nf = int(ds.get("NumberOfFrames", 1))
    samples = int(ds.SamplesPerPixel)
    arr = arr.reshape(nf, ds.Rows, ds.Columns, samples)
    if row["file"].startswith("prostate/"):
        canonical = arr[..., 0].transpose(2, 1, 0)
        spacing = float(ds.PixelSpacing[0])
        geometry_equal = abs(float(row["spacing_x_mm"]) - spacing) < 1e-12
        timing_equal = True
    else:
        canonical = arr.transpose(1, 2, 0, 3)
        if ds.PhotometricInterpretation == "MONOCHROME1":
            canonical = 255 - canonical
        spatial = [r for r in ds.get("SequenceOfUltrasoundRegions", [])
                   if r.RegionSpatialFormat == 1 and
                   r.PhysicalUnitsXDirection == 3 and r.PhysicalUnitsYDirection == 3]
        geometry_equal = not spatial or (
            abs(float(row["spacing_x_mm"]) - 10 * abs(spatial[0].PhysicalDeltaX)) < 1e-12
            and abs(float(row["spacing_y_mm"]) - 10 * abs(spatial[0].PhysicalDeltaY)) < 1e-12)
        timing_equal = True
        if "FrameTime" in ds and nf > 1:
            expected_last = float(ds.FrameTime) * (nf - 1) / 1000
            timing_equal = abs(float(row["last_time_s"]) - expected_last) < 1e-8
    reference_hash = hashlib.sha256(canonical.astype(np.uint8).tobytes(order="F")).hexdigest()
    result = dict(file=row["file"], samples=canonical.size,
                  pixel_equal=reference_hash == row.get("pixel_sha256"),
                  geometry_equal=geometry_equal, timing_equal=timing_equal,
                  python_pixel_sha256=reference_hash,
                  pydicom_version=pydicom.__version__, numpy_version=np.__version__)
    results.append(result)
    print(row["file"], result["pixel_equal"], geometry_equal, timing_equal, flush=True)
with (output / "independent-reference.csv").open("w") as f:
    writer = csv.DictWriter(f, fieldnames=results[0].keys(), lineterminator="\n")
    writer.writeheader()
    writer.writerows(results)
summary = dict(files=len(results), decoded_samples=sum(r["samples"] for r in results),
               all_pixels_equal=all(r["pixel_equal"] for r in results),
               all_geometry_equal=all(r["geometry_equal"] for r in results),
               all_timing_equal=all(r["timing_equal"] for r in results))
(output / "independent-summary.json").write_text(json.dumps(summary, indent=2) + "\n")
assert all(summary[k] for k in ("all_pixels_equal", "all_geometry_equal", "all_timing_equal"))
