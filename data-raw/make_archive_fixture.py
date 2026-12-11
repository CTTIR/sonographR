"""Deterministic synthetic ZIP fixtures for archive verification regressions."""
from pathlib import Path
import zipfile

root = Path(__file__).resolve().parents[1]
source = (root / "inst/extdata/synthetic-us.dcm").read_bytes()
output = root / "tests/testthat/fixtures"
output.mkdir(exist_ok=True)
for name, pixels in [("synthetic-package.zip", source),
                     ("synthetic-package-altered.zip", bytes([source[0] ^ 1]) + source[1:])]:
    with zipfile.ZipFile(output / name, "w") as archive:
        for member, payload in [("synthetic-us.dcm", pixels),
                                ("LICENSE", b"Synthetic fixture released under MIT.\n")]:
            info = zipfile.ZipInfo(member, date_time=(1980, 1, 1, 0, 0, 0))
            info.compress_type = zipfile.ZIP_DEFLATED
            archive.writestr(info, payload)
