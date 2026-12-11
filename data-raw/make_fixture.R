# Rebuild the independent synthetic DICOM fixture from analytic pixel values.
library(dicomr)
region <- dicom_dataset(RegionSpatialFormat=1L,RegionDataType=1L,RegionFlags=0L,
  RegionLocationMinX0=0L,RegionLocationMinY0=0L,RegionLocationMaxX1=7L,RegionLocationMaxY1=5L,
  PhysicalUnitsXDirection=3L,PhysicalUnitsYDirection=3L,PhysicalDeltaX=0.03,PhysicalDeltaY=0.05)
ds <- dicom_dataset(SOPClassUID="1.2.840.10008.5.1.4.1.1.3.1",
  SOPInstanceUID="2.25.2852214489689666689724753108248780288",Modality="US",
  Manufacturer="Synthetic phantom",FrameTime=40,
  BurnedInAnnotation="NO",SequenceOfUltrasoundRegions=list(region))
arr <- array(seq_len(3*6*8)-1L,c(3,6,8))
ds <- dcm_set_pixel_data(ds,arr,photometric_interpretation="MONOCHROME2",bits_allocated=8L)
write_dicom(ds,"inst/extdata/synthetic-us.dcm")
